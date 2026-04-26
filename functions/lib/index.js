"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.syncNearbyVendors = void 0;
const https_1 = require("firebase-functions/v2/https");
const logger = __importStar(require("firebase-functions/logger"));
const app_1 = require("firebase-admin/app");
const firestore_1 = require("firebase-admin/firestore");
(0, app_1.initializeApp)();
function mapTypesToCategory(types) {
    const t = new Set(types ?? []);
    if (t.has('cafe') || t.has('tea'))
        return 'tea';
    if (t.has('bakery') || t.has('meal_takeaway') || t.has('restaurant'))
        return 'meals';
    if (t.has('food'))
        return 'street_food';
    return 'other';
}
function cellKeyFromLatLng(lat, lng) {
    return `${lat.toFixed(2)},${lng.toFixed(2)}`;
}
exports.syncNearbyVendors = (0, https_1.onCall)({
    region: 'asia-south1',
    timeoutSeconds: 60,
    memory: '256MiB',
    secrets: ['GOOGLE_PLACES_API_KEY'],
}, async (request) => {
    if (!request.auth) {
        throw new https_1.HttpsError('unauthenticated', 'Sign in required');
    }
    const apiKey = process.env.GOOGLE_PLACES_API_KEY;
    if (!apiKey) {
        throw new https_1.HttpsError('failed-precondition', 'Missing GOOGLE_PLACES_API_KEY env var');
    }
    const { lat, lng, radiusMeters } = (request.data ?? {});
    if (typeof lat !== 'number' || typeof lng !== 'number') {
        throw new https_1.HttpsError('invalid-argument', 'Missing lat/lng');
    }
    const radius = typeof radiusMeters === 'number' ? radiusMeters : 1500;
    const db = (0, firestore_1.getFirestore)();
    const cellKey = cellKeyFromLatLng(lat, lng);
    const cacheRef = db.collection('vendor_sync_cache').doc(cellKey);
    const cacheSnap = await cacheRef.get();
    if (cacheSnap.exists) {
        const lastSyncAt = cacheSnap.get('lastSyncAt');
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
    const data = (await resp.json());
    if (!resp.ok) {
        throw new https_1.HttpsError('internal', 'Places API request failed', {
            status: resp.status,
            data,
        });
    }
    if (data.status !== 'OK' && data.status !== 'ZERO_RESULTS') {
        throw new https_1.HttpsError('internal', 'Places API error', {
            status: data.status,
            message: data.error_message,
        });
    }
    const batch = db.batch();
    for (const r of data.results) {
        const loc = r.geometry?.location;
        if (!loc)
            continue;
        const vendorRef = db.collection('vendors').doc(r.place_id);
        batch.set(vendorRef, {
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
            lastFetchedAt: firestore_1.FieldValue.serverTimestamp(),
        }, { merge: true });
    }
    batch.set(cacheRef, {
        lastSyncAt: firestore_1.FieldValue.serverTimestamp(),
        lastRadiusMeters: radius,
        lastRequestedByUid: request.auth.uid,
    }, { merge: true });
    await batch.commit();
    return {
        status: data.status,
        insertedOrUpdated: data.results.length,
        cellKey,
    };
});
