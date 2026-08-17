/**
 * AGC 认证服务封装（邮箱注册 / 登录 / 退出 / 注销）
 *
 * 依赖：entry/oh-package.json5 中的 "@hw-agconnect/auth"（仅此一个包）
 * 配置：AppScope/resources/rawfile/agconnect-services.json（由 AGC 控制台下载）
 * 说明：
 *  - 邮箱注册必须先通过 requestVerifyCode 申请验证码（AGC 强制邮箱验证）
 *  - 未配置 agconnect-services.json 时 init 失败，isConfigured() 返回 false，
 *    换算等无需登录的功能不受影响，登录页会提示"未配置 AGC"
 */
import auth from '@hw-agconnect/auth';
import { VerifyCodeAction } from '@hw-agconnect/auth';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';

export class AuthService {
  private static ready: boolean = false;

  /** EntryAbility.onCreate 调用：读取 rawfile 配置并初始化 AGC Auth SDK */
  static init(context: common.UIAbilityContext): void {
    try {
      const raw = context.resourceManager.getRawFileContentSync('agconnect-services.json');
      const json = util.TextDecoder.create('utf-8').decodeWithStream(raw);
      auth.init(context, json);
      AuthService.ready = true;
      console.info('[Auth] AGC Auth SDK initialized');
    } catch (e) {
      AuthService.ready = false;
      console.warn(`[Auth] AGC init failed（未配置 agconnect-services.json？）: ${JSON.stringify(e)}`);
    }
  }

  static isConfigured(): boolean {
    return AuthService.ready;
  }

  /**
   * 合规懒初始化：仅在用户已同意《用户协议》与《隐私政策》后调用。
   * 隐私合规要求（应用市场驳回 TOP 原因之一）：
   * 不得在取得同意前初始化会收集信息的 SDK。
   */
  static ensureInit(context: common.UIAbilityContext): boolean {
    if (AuthService.ready) {
      return true;
    }
    AuthService.init(context);
    return AuthService.ready;
  }

  /** 发送邮箱验证码（注册用，60 秒发送间隔） */
  static async sendVerifyCode(email: string): Promise<boolean> {
    try {
      await auth.requestVerifyCode({
        action: VerifyCodeAction.REGISTER_LOGIN,
        lang: 'zh_CN',
        sendInterval: 60,
        verifyCodeType: { email: email, kind: 'email' },
      });
      return true;
    } catch (e) {
      console.error(`[Auth] requestVerifyCode failed: ${JSON.stringify(e)}`);
      return false;
    }
  }

  /** 邮箱注册（需验证码；成功后自动登录）。返回邮箱或 null */
  static async register(email: string, password: string, verifyCode: string): Promise<string | null> {
    try {
      await auth.createUser({
        kind: 'email',
        email: email,
        password: password,
        verifyCode: verifyCode,
      });
      return email;
    } catch (e) {
      console.error(`[Auth] createUser failed: ${JSON.stringify(e)}`);
      return null;
    }
  }

  /**
   * 华为账号一键登录（HUAWEI ID 统一登录）。
   * SDK 会自动拉起系统华为账号授权页面，用户确认后完成登录；
   * 未注册过则自动创建 AGC 账号。返回展示名（昵称/邮箱）或 null。
   * 需在 AGC 控制台启用「华为账号」认证方式，见 docs/AGC配置指南.md。
   */
  static async loginWithHuawei(): Promise<string | null> {
    try {
      await auth.signIn({
        autoCreateUser: true,
        credentialInfo: { kind: 'hwid' },
      });
      const user = await auth.getCurrentUser();
      if (user) {
        const email = user.getEmail();
        if (email && email.length > 0) {
          return email;
        }
        const name = user.getDisplayName();
        if (name && name.length > 0) {
          return name;
        }
        return user.getUid();
      }
      return null;
    } catch (e) {
      console.error(`[Auth] hwid signIn failed: ${JSON.stringify(e)}`);
      return null;
    }
  }

  /** 邮箱 + 密码登录。返回邮箱或 null */
  static async login(email: string, password: string): Promise<string | null> {
    try {
      await auth.signIn({
        autoCreateUser: true,
        credentialInfo: {
          kind: 'email',
          email: email,
          password: password,
        },
      });
      return email;
    } catch (e) {
      console.error(`[Auth] signIn failed: ${JSON.stringify(e)}`);
      return null;
    }
  }

  /** 当前登录用户展示名（邮箱/昵称）；未登录/未配置返回空串 */
  static async getCurrentEmail(): Promise<string> {
    if (!AuthService.ready) {
      return '';
    }
    try {
      const user = await auth.getCurrentUser();
      if (user) {
        const email = user.getEmail();
        if (email && email.length > 0) {
          return email;
        }
        const name = user.getDisplayName();
        if (name && name.length > 0) {
          return name;
        }
        return user.getUid();
      }
      return '';
    } catch (e) {
      console.error(`[Auth] getCurrentUser failed: ${JSON.stringify(e)}`);
      return '';
    }
  }

  /** 退出登录 */
  static async logout(): Promise<void> {
    try {
      await auth.signOut();
    } catch (e) {
      console.error(`[Auth] signOut failed: ${JSON.stringify(e)}`);
    }
  }

  /**
   * 注销账号（AGC 服务器侧删除用户并清除本地缓存）。
   * deleteUser 属敏感操作：AGC 要求 5 分钟内登录过，否则会失败。
   * 因此先调用 userReauthenticate 用密码重认证，再执行注销。
   */
  static async deleteAccount(email: string, password: string): Promise<boolean> {
    try {
      const user = await auth.getCurrentUser();
      if (!user) {
        return false;
      }
      try {
        await user.userReauthenticate({
          credentialInfo: {
            kind: 'email',
            email: email,
            password: password,
          },
        });
      } catch (e) {
        console.warn(`[Auth] userReauthenticate failed: ${JSON.stringify(e)}`);
      }
      await auth.deleteUser();
      return true;
    } catch (e) {
      console.error(`[Auth] deleteUser failed: ${JSON.stringify(e)}`);
      return false;
    }
  }
}
