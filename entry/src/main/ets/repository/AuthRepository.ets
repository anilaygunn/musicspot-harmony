import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { AuthResponseDto } from '../model/Dto';
import { User } from '../model/User';

export class AuthSession {
  token: string;
  user: User;
  isNewUser: boolean;

  constructor(token: string, user: User, isNewUser: boolean) {
    this.token = token;
    this.user = user;
    this.isNewUser = isNewUser;
  }
}

interface EmailBody {
  email: string;
}

interface VerifyBody {
  email: string;
  token: string;
}

export class AuthRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async sendOtp(email: string): Promise<void> {
    const body: EmailBody = { email: email };
    await this.api.send(Endpoints.SEND_OTP, http.RequestMethod.POST, body);
  }

  async verifyOtp(email: string, code: string): Promise<AuthSession> {
    const body: VerifyBody = { email: email, token: code };
    const raw: string = await this.api.send(Endpoints.VERIFY_OTP, http.RequestMethod.POST, body);
    const dto: AuthResponseDto = Json.unwrap<AuthResponseDto>(raw);
    return new AuthSession(dto.token, User.fromDto(dto.user), dto.is_new_user ?? false);
  }
}
