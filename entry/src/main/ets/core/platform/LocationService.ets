import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

/** Just the two numbers the app actually uses. */
export class GeoPoint {
  latitude: number;
  longitude: number;

  constructor(latitude: number, longitude: number) {
    this.latitude = latitude;
    this.longitude = longitude;
  }
}

export interface ILocationService {
  /** Last known fix, or null before the first one arrives. */
  current(): GeoPoint | null;

  requestPermission(): Promise<boolean>;

  start(): void;

  stop(): void;

  /** Set by the container, which forwards fixes to the map socket. */
  onChange?: (point: GeoPoint) => void;
}

const PERMISSIONS: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];

/**
 * LocationManager.swift's counterpart. CoreLocation filtered by distance (10 m);
 * ContinuousLocationRequest only offers a time interval, so this reports every
 * two seconds — well inside the map socket's 10-second heartbeat.
 */
export class LocationService implements ILocationService {
  onChange?: (point: GeoPoint) => void;

  private last: GeoPoint | null = null;
  private listening: boolean = false;
  private handler: (location: geoLocationManager.Location) => void;

  constructor() {
    this.handler = (location: geoLocationManager.Location) => {
      const point: GeoPoint = new GeoPoint(location.latitude, location.longitude);
      this.last = point;
      this.onChange?.(point);
    };
  }

  current(): GeoPoint | null {
    return this.last;
  }

  async requestPermission(): Promise<boolean> {
    try {
      const manager = abilityAccessCtrl.createAtManager();
      const result = await manager.requestPermissionsFromUser(AppEnv.context, PERMISSIONS);
      // 0 means granted; anything else (-1 denied, 2 request invalid) is a no.
      return result.authResults.length > 0 && result.authResults.every((code: number) => code === 0);
    } catch (error) {
      const err = error as BusinessError;
      Logger.warn(`location permission request failed (${err.code}): ${err.message}`);
      return false;
    }
  }

  start(): void {
    if (this.listening) {
      return;
    }
    const request: geoLocationManager.ContinuousLocationRequest = {
      interval: 2,
      locationScenario: geoLocationManager.UserActivityScenario.DAILY_LIFE_SERVICE
    };
    try {
      geoLocationManager.on('locationChange', request, this.handler);
      this.listening = true;
    } catch (error) {
      const err = error as BusinessError;
      // Permission not granted yet, or location disabled device-wide.
      Logger.warn(`locationChange subscribe failed (${err.code}): ${err.message}`);
    }
  }

  stop(): void {
    if (!this.listening) {
      return;
    }
    try {
      geoLocationManager.off('locationChange', this.handler);
    } catch (error) {
      Logger.warn(`locationChange unsubscribe failed: ${error}`);
    }
    this.listening = false;
  }
}
