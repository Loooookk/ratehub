/**
 * 我的页：账号登录/注册入口、退出登录、注销账号
 */
import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { GlassCard } from './GlassCard';
import { AppKeys, SettingsService } from '../services/SettingsService';
import { AuthService } from '../services/AuthService';
import { PrefKeys } from '../common/Constants';

@Component
export struct MineTab {
  @StorageLink('app_user_email') userEmail: string = '';
  @StorageLink('app_vip_active') vip: boolean = false;
  @StorageLink('app_vip_expiry') vipExpiry: string = '';
  @State showDeleteSheet: boolean = false;
  @State deletePwd: string = '';

  aboutToAppear(): void {
    this.refreshUser();
  }

  private async refreshUser(): Promise<void> {
    // 仅当用户已同意《用户协议》与《隐私政策》时才初始化 AGC 并恢复登录态
    const ctx = getContext(this) as common.UIAbilityContext;
    const agreed = await SettingsService.getBoolean(ctx, PrefKeys.PRIVACY_AGREED, false);
    if (agreed && AuthService.ensureInit(ctx)) {
      const email = await AuthService.getCurrentEmail();
      AppStorage.setOrCreate<string>(AppKeys.USER_EMAIL, email);
    }
  }

  private async doLogout(): Promise<void> {
    await AuthService.logout();
    AppStorage.setOrCreate<string>(AppKeys.USER_EMAIL, '');
    promptAction.showToast({ message: $r('app.string.logout_success') });
  }

  private async doDeleteAccount(): Promise<void> {
    if (this.deletePwd.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.delete_password_hint') });
      return;
    }
    const ok = await AuthService.deleteAccount(this.userEmail, this.deletePwd.trim());
    this.showDeleteSheet = false;
    this.deletePwd = '';
    if (ok) {
      AppStorage.setOrCreate<string>(AppKeys.USER_EMAIL, '');
      promptAction.showToast({ message: $r('app.string.delete_success') });
    } else {
      promptAction.showToast({ message: $r('app.string.auth_error') });
    }
  }

  @Builder
  DeleteSheet() {
    Column({ space: 14 }) {
      Text($r('app.string.delete_account'))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.danger'))

      Text($r('app.string.delete_account_confirm'))
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .lineHeight(20)
        .width('100%')

      TextInput({ text: this.deletePwd, placeholder: $r('app.string.delete_password_hint') })
        .type(InputType.Password)
        .showPasswordIcon(true)
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_tertiary'))
        .caretColor($r('app.color.accent'))
        .backgroundColor($r('app.color.glass_fill_weak'))
        .borderRadius(14)
        .height(46)
        .padding({ left: 14, right: 14 })
        .onChange((v: string) => {
          this.deletePwd = v;
        })

      Row({ space: 12 }) {
        Button() {
          Text($r('app.string.cancel'))
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }
        .layoutWeight(1)
        .height(44)
        .backgroundColor($r('app.color.glass_fill_weak'))
        .borderRadius(22)
        .onClick(() => {
          this.showDeleteSheet = false;
          this.deletePwd = '';
        })

        Button() {
          Text($r('app.string.delete_confirm_btn'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_on_accent'))
        }
        .layoutWeight(1)
        .height(44)
        .backgroundColor($r('app.color.danger'))
        .borderRadius(22)
        .onClick(() => {
          this.doDeleteAccount();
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
      Text($r('app.string.tab_mine'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .padding({ left: 20, right: 20, top: 12, bottom: 4 })

      Scroll() {
        Column({ space: 12 }) {
          // 高级版状态（VIP 预留框架：当前免费体验期）
          GlassCard({ radius: 24, strong: true }) {
            Row({ space: 12 }) {
              Text('👑')
                .fontSize(34)
              Column({ space: 4 }) {
                Text($r('app.string.vip_title'))
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(this.vipExpiry ? this.vipExpiry : $r('app.string.vip_status_free'))
                  .fontSize(12)
                  .fontColor($r('app.color.success'))
                Text($r('app.string.vip_desc'))
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text($r('app.string.vip_future'))
                .fontSize(11)
                .fontColor($r('app.color.text_on_accent'))
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .borderRadius(14)
                .backgroundColor($r('app.color.accent'))
            }
            .width('100%')
            .padding(16)
          }

          if (!this.userEmail) {
            // 未登录
            GlassCard({ radius: 24 }) {
              Column({ space: 14 }) {
                Text('👤')
                  .fontSize(56)
                Text($r('app.string.not_logged_in'))
                  .fontSize(18)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text($r('app.string.login_hint'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))

                Button() {
                  Text($r('app.string.login_now'))
                    .fontSize(15)
                    .fontColor($r('app.color.text_on_accent'))
                }
                .width('80%')
                .height(42)
                .backgroundColor($r('app.color.accent'))
                .borderRadius(21)
                .onClick(() => {
                  router.pushUrl({ url: 'pages/Login' });
                })
              }
              .padding(24)
            }
          } else {
            // 已登录
            GlassCard({ radius: 24 }) {
              Column({ space: 14 }) {
                Text(this.userEmail.slice(0, 1).toUpperCase())
                  .fontSize(30)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_on_accent'))
                  .width(64)
                  .height(64)
                  .textAlign(TextAlign.Center)
                  .borderRadius(32)
                  .backgroundColor($r('app.color.accent'))

                Text(this.userEmail)
                  .fontSize(17)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })

                Button() {
                  Text($r('app.string.logout'))
                    .fontSize(15)
                    .fontColor($r('app.color.accent'))
                }
                .width('80%')
                .height(42)
                .backgroundColor($r('app.color.accent_soft'))
                .borderRadius(21)
                .onClick(() => {
                  this.doLogout();
                })

                Button() {
                  Text($r('app.string.delete_account'))
                    .fontSize(13)
                    .fontColor($r('app.color.danger'))
                }
                .width('80%')
                .height(36)
                .backgroundColor(Color.Transparent)
                .onClick(() => {
                  this.showDeleteSheet = true;
                })
              }
              .padding(24)
            }
          }
        }
        .padding({ left: 16, right: 16, bottom: 12 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showDeleteSheet, this.DeleteSheet(), {
      height: 340,
      showClose: true,
      dragBar: true,
    })
  }
}
