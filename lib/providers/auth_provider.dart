import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/user_repository.dart';
import '../data/models/user_model.dart';
import '../shared/utils/log_service.dart';

part 'auth_provider.g.dart';

@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  bool build() {
    logService.debug('[AuthNotifier] build: initial state = false');
    return false;
  }

  Future<bool> silentLogin() async {
    logService.debug('[AuthNotifier] silentLogin: 开始静默登录...');
    try {
      final userRepo = UserRepository();
      final user = await userRepo.getUserByPhone('13071103531');

      if (user != null) {
        logService.debug('[AuthNotifier] silentLogin: 找到默认账号 ${user.phone}');
        state = true;
        ref.read(currentUserNotifierProvider.notifier).setUser(user);
        logService.debug('[AuthNotifier] silentLogin: 登录成功');
        return true;
      }
      logService.debug('[AuthNotifier] silentLogin: 未找到默认账号');
      return false;
    } catch (e) {
      logService.error('[AuthNotifier] silentLogin: 异常 $e');
      return false;
    }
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

    final newUser = UserModel(
      userId: DateTime.now().millisecondsSinceEpoch.toString(),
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

    await userRepository.saveUserToDatabase(newUser, password: password);
    state = true;
    ref.read(currentUserNotifierProvider.notifier).setUser(newUser);
    logService.debug('[AuthNotifier] register: 注册成功');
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