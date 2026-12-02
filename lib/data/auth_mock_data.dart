import '../models/auth_user.dart';

class MockCredential {
  const MockCredential({required this.user, required this.password});

  final AuthUser user;
  final String password;
}

abstract final class AuthMockData {
  static const demoEmail = 'demo@lume.vn';
  static const demoPassword = 'Lume123!';

  static const credentials = <MockCredential>[
    MockCredential(
      user: AuthUser(
        id: 'profile_01',
        displayName: 'Minh Anh',
        username: 'minhanh.daily',
        email: demoEmail,
        avatarUrl: 'https://i.pravatar.cc/240?img=47',
      ),
      password: demoPassword,
    ),
    MockCredential(
      user: AuthUser(
        id: 'profile_02',
        displayName: 'Gia Huy',
        username: 'huyframes',
        email: 'huy@lume.vn',
        avatarUrl: 'https://i.pravatar.cc/240?img=11',
      ),
      password: 'Huy12345!',
    ),
    MockCredential(
      user: AuthUser(
        id: 'profile_03',
        displayName: 'Hà My',
        username: 'hamy.moves',
        email: 'hamy@lume.vn',
        avatarUrl: 'https://i.pravatar.cc/240?img=32',
      ),
      password: 'Hamy1234!',
    ),
  ];
}
