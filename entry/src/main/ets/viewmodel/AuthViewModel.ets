import { ApiError } from '../core/net/ApiError';
import { Strings } from '../core/util/Strings';
import { AuthRepository, AuthSession } from '../repository/AuthRepository';
import { AppState } from './AppState';

export enum AuthStep {
  EmailInput,
  OtpInput
}

const RESEND_SECONDS: number = 60;
const OTP_LENGTH: number = 6;

/**
 * Email + OTP sign-in. iOS drove the screen change with a NavigationPath; here
 * `step` is the state and the page's NavPathStack follows it.
 */
@ObservedV2
export class AuthViewModel {
  @Trace email: string = '';
  @Trace otpCode: string = '';
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string | null = null;
  @Trace resendCooldown: number = 0;
  @Trace step: AuthStep = AuthStep.EmailInput;

  private auth: AuthRepository;
  private cooldownTimer: number = -1;

  constructor(auth: AuthRepository) {
    this.auth = auth;
  }

  async continueWithEmail(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    const trimmed: string = this.email.trim();
    if (trimmed.length === 0 || !trimmed.includes('@')) {
      this.errorMessage = Strings.get($r('app.string.error_invalid_email'));
      return;
    }
    this.email = trimmed;
    this.errorMessage = null;
    this.isLoading = true;
    try {
      await this.auth.sendOtp(this.email);
      this.step = AuthStep.OtpInput;
      this.startResendCooldown();
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isLoading = false;
  }

  async verifyOtp(appState: AppState): Promise<void> {
    if (this.isLoading) {
      return;
    }
    if (this.otpCode.length !== OTP_LENGTH) {
      this.errorMessage = Strings.get($r('app.string.error_incomplete_otp'));
      return;
    }
    this.errorMessage = null;
    this.isLoading = true;
    try {
      const session: AuthSession = await this.auth.verifyOtp(this.email, this.otpCode);
      appState.signIn(session.token, session.isNewUser);
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isLoading = false;
  }

  async resendCode(): Promise<void> {
    if (this.resendCooldown > 0) {
      return;
    }
    try {
      await this.auth.sendOtp(this.email);
      this.startResendCooldown();
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  /** Call from the page's aboutToDisappear so the timer cannot outlive it. */
  dispose(): void {
    this.stopCooldown();
  }

  private startResendCooldown(): void {
    this.stopCooldown();
    this.resendCooldown = RESEND_SECONDS;
    this.cooldownTimer = setInterval(() => {
      this.resendCooldown--;
      if (this.resendCooldown <= 0) {
        this.stopCooldown();
      }
    }, 1000);
  }

  private stopCooldown(): void {
    if (this.cooldownTimer !== -1) {
      clearInterval(this.cooldownTimer);
      this.cooldownTimer = -1;
    }
  }
}
