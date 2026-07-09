import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/user_repository.dart';
import '../data/models/user_model.dart';
import '../data/cache/replay_cache.dart';
import '../shared/utils/log_service.dart';

part 'auth_provider.g.dart';

@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  @override
  bool build() {
    logService.debug('[AuthNotifier] build: initial state = false');
    return false;
  }

  Future<void> login(String phone, String password) async {
    logService.debug('[AuthNotifier] login: 开始登录 phone=$phone');

    final userRepository = UserRepository();
    final isValid = await userRepository.verifyPassword(phone, password);
    logService.debug('[AuthNotifier] login: verifyPassword=$isValid');

    if (!isValid) {
      throw Exception('手机号或密码错误');
    }

    final user = await userRepository.getUserByPhone(phone);
    if (user == null) {
      throw Exception('手机号或密码错误');
    }

    logService.debug('[AuthNotifier] login: 用户 $phone 登录成功');
    state = true;
    ref.read(currentUserNotifierProvider.notifier).setUser(user);
    logService.debug('[AuthNotifier] login: currentUserNotifier 已设置');

    // 登录成功后初始化复盘缓存
    if (user.dbId != null) {
      logService.debug('[AuthNotifier] login: 初始化复盘缓存 userId=${user.dbId}');
      await ReplayCache().initialize(user.dbId!);
    }
  }

  Future<void> logout() async {
    logService.debug('[AuthNotifier] logout');
    state = false;
    ref.read(currentUserNotifierProvider.notifier).clearUser();
  }

  Future<bool> register(String phone, String password, String email) async {
    logService.debug('[AuthNotifier] register: phone=$phone');

    final userRepository = UserRepository();

    final existingUser = await userRepository.getUserByPhone(phone);
    if (existingUser != null) {
      throw Exception('该手机号已注册，请直接登录或找回密码');
    }

    // 创建新用户（不带 dbId，保存后从数据库获取）
    final newUser = UserModel(
      userId: DateTime.now().millisecondsSinceEpoch.toString(),
      dbId: null, // 保存后由 userRepository 设置
      phone: phone,
      nickname: 'K线新手',
      avatarUrl: '',
      level: MemberLevel.bronze,
      trainingCount: 0,
      totalReturnPercent: 0.0,
      winCount: 0,
      totalTrades: 0,
      learningProgress: 0,
      createdAt: DateTime.now(),
    );

    // 保存后重新获取带 dbId 的用户
    await userRepository.saveUserToDatabase(newUser, password: password);
    final savedUser = await userRepository.getUserByPhone(phone);
    if (savedUser == null) {
      throw Exception('注册失败，无法获取用户信息');
    }

    state = true;
    ref.read(currentUserNotifierProvider.notifier).setUser(savedUser);
    logService.debug('[AuthNotifier] register: 注册成功');

    // 注册成功后初始化复盘缓存
    if (savedUser.dbId != null) {
      logService
          .debug('[AuthNotifier] register: 初始化复盘缓存 userId=${savedUser.dbId}');
      await ReplayCache().initialize(savedUser.dbId!);
    }

    return true;
  }
}

@Riverpod(keepAlive: true)
class CurrentUserNotifier extends _$CurrentUserNotifier {
  @override
  UserModel? build() {
    logService.debug('[CurrentUserNotifier] build: null');
    return null;
  }

  void setUser(UserModel user) {
    logService.debug('[CurrentUserNotifier] setUser: ${user.phone}');
    state = user;
  }

  void clearUser() {
    logService.debug('[CurrentUserNotifier] clearUser');
    state = null;
  }
}
