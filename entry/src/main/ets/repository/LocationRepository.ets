import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { CheckInStatusDto } from '../model/Dto';

interface CheckInBody {
  latitude: number;
  longitude: number;
}

/**
 * Check-in is what gates location sharing: the map socket only sends
 * coordinates while the user is checked in (same promise as on iOS).
 */
export class LocationRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async checkIn(latitude: number, longitude: number): Promise<void> {
    const body: CheckInBody = { latitude: latitude, longitude: longitude };
    await this.api.send(Endpoints.CHECK_IN, http.RequestMethod.POST, body);
  }

  /** Same path as check-in, DELETE instead of POST. */
  async checkOut(): Promise<void> {
    await this.api.send(Endpoints.CHECK_IN, http.RequestMethod.DELETE);
  }

  async isCheckedIn(): Promise<boolean> {
    const raw: string = await this.api.send(Endpoints.CHECK_IN_STATUS, http.RequestMethod.GET);
    return Json.unwrap<CheckInStatusDto>(raw).checked_in ?? false;
  }
}
