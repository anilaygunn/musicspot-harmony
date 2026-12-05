import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { Logger } from '../core/util/Logger';
import { Strings } from '../core/util/Strings';
import { ReportedDto } from '../model/Dto';

/** Wire values — do not rename, the backend matches on them. */
export enum ReportTargetType {
  Drop = 'drop',
  Comment = 'comment',
  Message = 'message'
}

export enum ReportReason {
  Spam = 'spam',
  Harassment = 'harassment',
  Inappropriate = 'inappropriate',
  Other = 'other'
}

/** Order shown in the report sheet, same as iOS CaseIterable. */
export class ReportReasons {
  static readonly ALL: ReportReason[] = [
    ReportReason.Spam,
    ReportReason.Harassment,
    ReportReason.Inappropriate,
    ReportReason.Other
  ];

  static displayName(reason: ReportReason): string {
    switch (reason) {
      case ReportReason.Spam:
        return Strings.get($r('app.string.report_reason_spam'));
      case ReportReason.Harassment:
        return Strings.get($r('app.string.report_reason_harassment'));
      case ReportReason.Inappropriate:
        return Strings.get($r('app.string.report_reason_inappropriate'));
      default:
        return Strings.get($r('app.string.report_reason_other'));
    }
  }
}

interface ReportBody {
  target_type: string;
  target_id: string;
  reason: string;
  note?: string;
}

export class ReportRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  /**
   * Resolves true unless the request itself failed: a 2xx with an unreadable
   * body still counts as reported, so the user is never told it failed when
   * the server took it (same as iOS).
   */
  async report(targetType: ReportTargetType, targetId: string,
               reason: ReportReason, note?: string): Promise<boolean> {
    const body: ReportBody = {
      target_type: targetType as string,
      target_id: targetId,
      reason: reason as string
    };
    if (note !== undefined && note.length > 0) {
      body.note = note;
    }
    const raw: string = await this.api.send(Endpoints.REPORT, http.RequestMethod.POST, body);
    try {
      return Json.unwrap<ReportedDto>(raw).reported ?? true;
    } catch (err) {
      Logger.warn('report accepted but response was unreadable');
      return true;
    }
  }
}
