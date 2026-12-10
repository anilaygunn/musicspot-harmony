import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

export class GeoPoint {
  latitude: number;
  longitude: number;

  constructor(latitude: number, longitude: number) {
    this.latitude = latitude;
    this.longitude = longitude;
  }
}

export interface ILocationService {
  current(): GeoPoint | null;

  requestPermission(): Promise<boolean>;

  start(): void;

  stop(): void;

  onChange?: (point: GeoPoint) => void;
}

const PERMISSIONS: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];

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
