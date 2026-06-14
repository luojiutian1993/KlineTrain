// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/user_model.dart';
import 'package:kline_trainer/data/repositories/user_repository.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

void main() {
  late UserRepository userRepository;

  setUpAll(() async {
    // 初始化 Flutter binding
    TestWidgetsFlutterBinding.ensureInitialized();

    // 初始化数据库
    await DatabaseService.instance.initialize();
    userRepository = UserRepository();
  });

  tearDownAll(() async {
    await DatabaseService.instance.close();
  });

  group('UserRepository 数据库测试', () {
    test('测试1: 初始状态下数据库应该没有用户', () async {
      // 清理数据
      await userRepository.deleteAllUsers();

      final user = await userRepository.getCurrentUser();
      expect(user, isNull);
      logService.debug('✅ 测试1通过: 初始数据库为空');
    });

    test('测试2: 创建测试用户并保存到数据库', () async {
      final testUser = UserModel(
        userId: 'test_001',
        phone: '13800138001',
        nickname: '测试用户1',
        avatarUrl: 'https://example.com/avatar1.png',
        level: MemberLevel.silver,
        trainingCount: 10,
        totalReturnPercent: 15.5,
        winCount: 7,
        totalTrades: 10,
        learningProgress: 60,
        createdAt: DateTime.now(),
      );

      await userRepository.saveUserToDatabase(testUser);

      // 验证保存成功
      final savedUser = await userRepository.getCurrentUser();
      expect(savedUser, isNotNull);
      expect(savedUser!.phone, equals('13800138001'));
      expect(savedUser.nickname, equals('测试用户1'));
      expect(savedUser.level, equals(MemberLevel.silver));
      logService.debug('✅ 测试2通过: 用户创建并保存成功');
      logService.debug('   用户手机号: ${savedUser.phone}');
      logService.debug('   用户昵称: ${savedUser.nickname}');
      logService.debug('   会员等级: ${savedUser.level.label}');
    });

    test('测试3: 更新用户资料', () async {
      // 先确保有用户
      var user = await userRepository.getCurrentUser();
      if (user == null) {
        await userRepository.fetchUserProfile();
        user = await userRepository.getCurrentUser();
      }

      // 更新昵称和头像
      await userRepository.updateProfile(
        nickname: '更新后的昵称',
        avatarUrl: 'https://example.com/new_avatar.png',
      );

      // 重新获取验证更新
      final updatedUser = await userRepository.getCurrentUser();
      expect(updatedUser, isNotNull);
      expect(updatedUser!.nickname, equals('更新后的昵称'));
      expect(
          updatedUser.avatarUrl, equals('https://example.com/new_avatar.png'));
      logService.debug('✅ 测试3通过: 用户资料更新成功');
      logService.debug('   新昵称: ${updatedUser.nickname}');
      logService.debug('   新头像: ${updatedUser.avatarUrl}');
    });

    test('测试4: 查询所有用户', () async {
      // 创建第二个用户
      final testUser2 = UserModel(
        userId: 'test_002',
        phone: '13800138002',
        nickname: '测试用户2',
        avatarUrl: '',
        level: MemberLevel.gold,
        trainingCount: 20,
        totalReturnPercent: 25.0,
        winCount: 15,
        totalTrades: 20,
        learningProgress: 80,
        createdAt: DateTime.now(),
      );
      await userRepository.saveUserToDatabase(testUser2);

      // 查询所有用户
      final allUsers = await userRepository.getAllUsersFromDatabase();
      expect(allUsers.length, greaterThanOrEqualTo(2));
      logService.debug('✅ 测试4通过: 查询到 ${allUsers.length} 个用户');

      for (var i = 0; i < allUsers.length; i++) {
        final u = allUsers[i];
        logService.debug(
            '   用户${i + 1}: ${u.nickname} (${u.phone}) - ${u.level.label}');
      }
    });

    test('测试5: fetchUserProfile 自动创建用户', () async {
      // 清理所有用户
      await userRepository.deleteAllUsers();

      // 调用 fetchUserProfile 应该自动创建测试用户
      final user = await userRepository.fetchUserProfile();
      expect(user, isNotNull);
      expect(user.phone, isNotEmpty);
      logService.debug('✅ 测试5通过: fetchUserProfile 自动创建用户');
      logService.debug('   自动创建的用户: ${user.nickname} (${user.phone})');
    });

    test('测试6: 验证数据库中的用户数据', () async {
      final allUsers = await userRepository.getAllUsersFromDatabase();

      logService.debug('\n📊 数据库用户数据汇总:');
      logService.debug('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      logService.debug('总用户数: ${allUsers.length}');
      logService.debug('');

      for (final user in allUsers) {
        logService.debug('用户ID: ${user.userId}');
        logService.debug('  手机号: ${user.phone}');
        logService.debug('  昵称: ${user.nickname}');
        logService
            .debug('  头像: ${user.avatarUrl.isEmpty ? "未设置" : user.avatarUrl}');
        logService.debug('  等级: ${user.level.label} (${user.level.value})');
        logService.debug('  训练次数: ${user.trainingCount}');
        logService.debug('  总收益率: ${user.totalReturnPercent}%');
        logService.debug(
            '  胜率: ${user.totalTrades > 0 ? (user.winCount / user.totalTrades * 100).toStringAsFixed(1) : 0}%');
        logService.debug('  学习进度: ${user.learningProgress}%');
        logService.debug('  创建时间: ${user.createdAt}');
        logService.debug('');
      }
      logService.debug('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      expect(allUsers.isNotEmpty, isTrue);
      logService.debug('✅ 测试6通过: 数据库数据验证完成');
    });
  });
}
