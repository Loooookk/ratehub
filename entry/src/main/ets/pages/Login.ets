/**
 * 登录 / 注册页（AGC 邮箱密码认证 + 邮箱验证码）
 */
import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { GlassCard } from '../components/GlassCard';
import { AppKeys, SettingsService } from '../services/SettingsService';
import { AuthService } from '../services/AuthService';
import { PrefKeys } from '../common/Constants';

@Entry
@Component
export struct Login {
  @State mode: string = 'login'; // 'login' | 'register'
  @State email: string = '';
  @State pwd: string = '';
  @State pwd2: string = '';
  @State verifyCode: string = '';
  @State busy: boolean = false;
  @State countdown: number = 0;
  @State showConsent: boolean = false;
  private agreed: boolean = false;
  private countdownTimer: number = -1;

  aboutToAppear(): void {
    this.checkConsent();
  }

  private async checkConsent(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.agreed = await SettingsService.getBoolean(ctx, PrefKeys.PRIVACY_AGREED, false);
    if (!this.agreed) {
      this.showConsent = true;
    } else {
      // 已同意过：补做懒初始化，恢复登录态
      AuthService.ensureInit(ctx);
    }
  }

  private agreeConsent(): void {
    this.agreed = true;
    const ctx = getContext(this) as common.UIAbilityContext;
    SettingsService.putBoolean(ctx, PrefKeys.PRIVACY_AGREED, true);
    AuthService.ensureInit(ctx);
    this.showConsent = false;
  }

  aboutToDisappear(): void {
    if (this.countdownTimer >= 0) {
      clearInterval(this.countdownTimer);
      this.countdownTimer = -1;
    }
  }

  private isRegister(): boolean {
    return this.mode === 'register';
  }

  private validEmail(): boolean {
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(this.email.trim());
  }

  private toastKey(key: string): void {
    let msg: Resource = $r('app.string.auth_error');
    if (key === 'email_invalid') {
      msg = $r('app.string.email_invalid');
    } else if (key === 'pwd_too_short') {
      msg = $r('app.string.pwd_too_short');
    } else if (key === 'pwd_mismatch') {
      msg = $r('app.string.pwd_mismatch');
    } else if (key === 'code_required') {
      msg = $r('app.string.code_required');
    } else if (key === 'code_sent') {
      msg = $r('app.string.code_sent');
    } else if (key === 'agc_not_configured') {
      msg = $r('app.string.agc_not_configured');
    } else if (key === 'consent_required') {
      msg = $r('app.string.consent_required');
    }
    promptAction.showToast({ message: msg });
  }

  private validate(): string | null {
    if (!this.validEmail()) {
      return 'email_invalid';
    }
    if (this.pwd.length < 6) {
      return 'pwd_too_short';
    }
    if (this.isRegister()) {
      if (this.pwd !== this.pwd2) {
        return 'pwd_mismatch';
      }
      if (this.verifyCode.trim().length === 0) {
        return 'code_required';
      }
    }
    return null;
  }

  private startCountdown(): void {
    this.countdown = 60;
    this.countdownTimer = setInterval(() => {
      this.countdown--;
      if (this.countdown <= 0) {
        clearInterval(this.countdownTimer);
        this.countdownTimer = -1;
      }
    }, 1000);
  }

  private async sendCode(): Promise<void> {
    if (!this.validEmail()) {
      this.toastKey('email_invalid');
      return;
    }
    if (this.countdown > 0) {
      return;
    }
    if (!this.agreed) {
      this.showConsent = true;
      this.toastKey('consent_required');
      return;
    }
    if (!AuthService.isConfigured()) {
      this.toastKey('agc_not_configured');
      return;
    }
    const ok = await AuthService.sendVerifyCode(this.email.trim());
    if (ok) {
      this.toastKey('code_sent');
      this.startCountdown();
    } else {
      this.toastKey('auth_error');
    }
  }

  private async submit(): Promise<void> {
    const errKey = this.validate();
    if (errKey) {
      this.toastKey(errKey);
      return;
    }
    if (!this.agreed) {
      this.showConsent = true;
      this.toastKey('consent_required');
      return;
    }
    if (!AuthService.isConfigured()) {
      this.toastKey('agc_not_configured');
      return;
    }
    this.busy = true;
    try {
      const email = this.isRegister()
        ? await AuthService.register(this.email.trim(), this.pwd, this.verifyCode.trim())
        : await AuthService.login(this.email.trim(), this.pwd);
      if (email) {
        AppStorage.setOrCreate<string>(AppKeys.USER_EMAIL, email);
        promptAction.showToast({
          message: this.isRegister() ? $r('app.string.register_success') : $r('app.string.login_success'),
        });
        router.back();
      } else {
        this.toastKey('auth_error');
      }
    } catch (e) {
      console.error(`[Login] auth failed: ${JSON.stringify(e)}`);
      this.toastKey('auth_error');
    } finally {
      this.busy = false;
    }
  }

  /** 华为账号一键登录：SDK 自动拉起系统华为账号授权页面 */
  private async doHuaweiLogin(): Promise<void> {
    if (!this.agreed) {
      this.showConsent = true;
      this.toastKey('consent_required');
      return;
    }
    AuthService.ensureInit(getContext(this) as common.UIAbilityContext);
    if (!AuthService.isConfigured()) {
      this.toastKey('agc_not_configured');
      return;
    }
    this.busy = true;
    try {
      const display = await AuthService.loginWithHuawei();
      if (display) {
        AppStorage.setOrCreate<string>(AppKeys.USER_EMAIL, display);
        promptAction.showToast({ message: $r('app.string.login_success') });
        router.back();
      } else {
        this.toastKey('auth_error');
      }
    } catch (e) {
      console.error(`[Login] hwid login failed: ${JSON.stringify(e)}`);
      this.toastKey('auth_error');
    } finally {
      this.busy = false;
    }
  }

  @Builder
  ConsentSheet() {
    Column({ space: 14 }) {
      Text($r('app.string.consent_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))

      Scroll() {
        Text($r('app.string.consent_body'))
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .width('100%')
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)

      Row({ space: 12 }) {
        Button() {
          Text($r('app.string.consent_disagree'))
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }
        .layoutWeight(1)
        .height(44)
        .backgroundColor($r('app.color.glass_fill_weak'))
        .borderRadius(22)
        .onClick(() => {
          this.showConsent = false;
        })

        Button() {
          Text($r('app.string.consent_agree'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_on_accent'))
        }
        .layoutWeight(1)
        .height(44)
        .backgroundColor($r('app.color.accent'))
        .borderRadius(22)
        .onClick(() => {
          this.agreeConsent();
        })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      // 顶部返回
      Row() {
        Button() {
          Text('‹')
            .fontSize(28)
            .fontColor($r('app.color.text_primary'))
        }
        .width(40)
        .height(40)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          router.back();
        })
        Blank()
      }
      .width('100%')
      .padding({ left: 8, right: 8, top: 8 })

      Scroll() {
        Column({ space: 20 }) {
          Text(this.isRegister() ? $r('app.string.register_title') : $r('app.string.login_title'))
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .margin({ top: 24 })

          GlassCard({ radius: 26, strong: true }) {
            Column({ space: 14 }) {
              // 邮箱
              TextInput({ text: this.email, placeholder: $r('app.string.email_hint') })
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .caretColor($r('app.color.accent'))
                .backgroundColor($r('app.color.glass_fill_weak'))
                .borderRadius(14)
                .height(48)
                .padding({ left: 14, right: 14 })
                .onChange((v: string) => {
                  this.email = v;
                })

              // 密码
              TextInput({ text: this.pwd, placeholder: $r('app.string.password_hint') })
                .type(InputType.Password)
                .showPasswordIcon(true)
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .caretColor($r('app.color.accent'))
                .backgroundColor($r('app.color.glass_fill_weak'))
                .borderRadius(14)
                .height(48)
                .padding({ left: 14, right: 14 })
                .onChange((v: string) => {
                  this.pwd = v;
                })

              if (this.isRegister()) {
                TextInput({ text: this.pwd2, placeholder: $r('app.string.password_confirm_hint') })
                  .type(InputType.Password)
                  .showPasswordIcon(true)
                  .fontSize(16)
                  .fontColor($r('app.color.text_primary'))
                  .placeholderColor($r('app.color.text_tertiary'))
                  .caretColor($r('app.color.accent'))
                  .backgroundColor($r('app.color.glass_fill_weak'))
                  .borderRadius(14)
                  .height(48)
                  .padding({ left: 14, right: 14 })
                  .onChange((v: string) => {
                    this.pwd2 = v;
                  })

                // 验证码（邮箱注册必须）
                Row({ space: 10 }) {
                  TextInput({ text: this.verifyCode, placeholder: $r('app.string.verify_code_hint') })
                    .fontSize(16)
                    .fontColor($r('app.color.text_primary'))
                    .placeholderColor($r('app.color.text_tertiary'))
                    .caretColor($r('app.color.accent'))
                    .backgroundColor($r('app.color.glass_fill_weak'))
                    .borderRadius(14)
                    .height(48)
                    .padding({ left: 14, right: 14 })
                    .layoutWeight(1)
                    .onChange((v: string) => {
                      this.verifyCode = v;
                    })

                  Button() {
                    Text(this.countdown > 0 ? `${this.countdown}s` : $r('app.string.send_code'))
                      .fontSize(13)
                      .fontColor($r('app.color.accent'))
                  }
                  .width(110)
                  .height(48)
                  .backgroundColor($r('app.color.accent_soft'))
                  .borderRadius(14)
                  .enabled(this.countdown <= 0)
                  .onClick(() => {
                    this.sendCode();
                  })
                }
                .width('100%')
              }

              Button() {
                Text(this.busy
                  ? '…'
                  : (this.isRegister() ? $r('app.string.register_title') : $r('app.string.login_title')))
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_on_accent'))
              }
              .width('100%')
              .height(48)
              .backgroundColor($r('app.color.accent'))
              .borderRadius(24)
              .enabled(!this.busy)
              .onClick(() => {
                this.submit();
              })

              Text(this.isRegister() ? $r('app.string.to_login') : $r('app.string.to_register'))
                .fontSize(14)
                .fontColor($r('app.color.accent'))
                .padding({ top: 6, bottom: 6 })
                .onClick(() => {
                  this.mode = this.isRegister() ? 'login' : 'register';
                  this.pwd2 = '';
                  this.verifyCode = '';
                })
            }
            .padding(20)
            .alignItems(HorizontalAlign.Start)
          }

          // 华为账号统一登录
          Row() {
            Column()
              .height(1)
              .layoutWeight(1)
              .backgroundColor($r('app.color.divider'))
            Text('·')
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ left: 10, right: 10 })
            Column()
              .height(1)
              .layoutWeight(1)
              .backgroundColor($r('app.color.divider'))
          }
          .width('100%')
          .margin({ top: 8 })

          GlassCard({ radius: 22, sheen: false }) {
            Row({ space: 12 }) {
              Text('H')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .width(34)
                .height(34)
                .textAlign(TextAlign.Center)
                .borderRadius(17)
                .backgroundColor($r('app.color.huawei_red'))

              Column({ space: 2 }) {
                Text($r('app.string.login_hwid'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text($r('app.string.login_hwid_desc'))
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('›')
                .fontSize(18)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding(16)
          }
          .onClick(() => {
            this.doHuaweiLogin();
          })

          Text('注册即表示同意《用户协议》与《隐私政策》')
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .padding({ left: 20, right: 20, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 180,
      colors: [
        [$r('app.color.bg_gradient_top'), 0.0],
        [$r('app.color.bg_gradient_bottom'), 1.0],
      ],
    })
    .bindSheet($$this.showConsent, this.ConsentSheet(), {
      height: 320,
      showClose: false,
      dragBar: true,
    })
  }
}
