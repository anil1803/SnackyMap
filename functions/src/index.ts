import { onCall, HttpsError, type CallableRequest } from 'firebase-functions/v2/https';
import * as logger from 'firebase-functions/logger';
import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

initializeApp();

type PlacesNearbyResponse = {
  results: Array<{
    place_id: string;
    name: string;
    vicinity?: string;
    geometry?: {
      location?: {
        lat: number;
        lng: number;
      };
    };
    types?: string[];
  }>;
  status: string;
  error_message?: string;
};

function mapTypesToCategory(types: string[] | undefined): string {
  const t = new Set(types ?? []);
  if (t.has('cafe') || t.has('tea')) return 'tea';
  if (t.has('bakery') || t.has('meal_takeaway') || t.has('restaurant')) return 'meals';
  if (t.has('food')) return 'street_food';
  return 'other';
}

function cellKeyFromLatLng(lat: number, lng: number): string {
  return `${lat.toFixed(2)},${lng.toFixed(2)}`;
}

export const syncNearbyVendors = onCall(
  {
    region: 'asia-south1',
    timeoutSeconds: 60,
    memory: '256MiB',
    secrets: ['GOOGLE_PLACES_API_KEY'],
  },
  async (request: CallableRequest) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required');
    }

    const apiKey = process.env.GOOGLE_PLACES_API_KEY;
    if (!apiKey) {
      throw new HttpsError('failed-precondition', 'Missing GOOGLE_PLACES_API_KEY env var');
    }

    const { lat, lng, radiusMeters } = (request.data ?? {}) as {
      lat?: number;
      lng?: number;
      radiusMeters?: number;
    };

    if (typeof lat !== 'number' || typeof lng !== 'number') {
      throw new HttpsError('invalid-argument', 'Missing lat/lng');
    }

    const radius = typeof radiusMeters === 'number' ? radiusMeters : 1500;

    const db = getFirestore();
    const cellKey = cellKeyFromLatLng(lat, lng);
    const cacheRef = db.collection('vendor_sync_cache').doc(cellKey);
    const cacheSnap = await cacheRef.get();

    if (cacheSnap.exists) {
      const lastSyncAt = cacheSnap.get('lastSyncAt') as
        | { toDate: () => Date }
        | undefined;
      if (lastSyncAt) {
        const diffMs = Date.now() - lastSyncAt.toDate().getTime();
        const ttlMs = 12 * 60 * 60 * 1000;
        if (diffMs >= 0 && diffMs < ttlMs) {
          logger.info('Skipping places sync (cache hit)', { cellKey });
          return {
            status: 'CACHED',
            insertedOrUpdated: 0,
            cellKey,
          };
        }
      }
    }

    const url = new URL('https://maps.googleapis.com/maps/api/place/nearbysearch/json');
    url.searchParams.set('location', `${lat},${lng}`);
    url.searchParams.set('radius', `${radius}`);
    url.searchParams.set('type', 'restaurant');
    url.searchParams.set('key', apiKey);

    logger.info('Fetching places nearby', { lat, lng, radius });

    const resp = await fetch(url.toString());
    const data = (await resp.json()) as PlacesNearbyResponse;

    if (!resp.ok) {
      throw new HttpsError('internal', 'Places API request failed', {
        status: resp.status,
        data,
      });
    }

    if (data.status !== 'OK' && data.status !== 'ZERO_RESULTS') {
      throw new HttpsError('internal', 'Places API error', {
        status: data.status,
        message: data.error_message,
      });
    }

    const batch = db.batch();

    for (const r of data.results) {
      const loc = r.geometry?.location;
      if (!loc) continue;

      const vendorRef = db.collection('vendors').doc(r.place_id);
      batch.set(
        vendorRef,
        {
          name: r.name ?? '',
          category: mapTypesToCategory(r.types),
          phone: '',
          lat: loc.lat,
          lng: loc.lng,
          geohash: '',
          addressText: r.vicinity ?? null,
          openingHours: null,
          isActive: true,
          photoUrl: null,
          verified: false,
          source: 'google_places',
          googlePlaceId: r.place_id,
          lastFetchedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    }

    batch.set(
      cacheRef,
      {
        lastSyncAt: FieldValue.serverTimestamp(),
        lastRadiusMeters: radius,
        lastRequestedByUid: request.auth.uid,
      },
      { merge: true },
    );

    await batch.commit();

    return {
      status: data.status,
      insertedOrUpdated: data.results.length,
      cellKey,
    };
  },
);
