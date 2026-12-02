import '../data/auth_controller.dart';
import '../repositories/api/security_repository.dart';
import '../repositories/api/auth_repository_impl.dart';
import '../repositories/api/post_repository_impl.dart';
import '../repositories/api/user_repository_impl.dart';
import '../repositories/api/media_repository_impl.dart';
import '../repositories/api/moment_repository_impl.dart';
import '../repositories/api/chat_repository_impl.dart';
import '../repositories/api/shop_repository_impl.dart';
import '../repositories/api/commerce_repository_impl.dart';
import '../repositories/api/explore_repository_impl.dart';
import '../repositories/api/notification_repository_impl.dart';
import '../repositories/api/payment_repository_impl.dart';
import '../services/push_notification_service.dart';
import '../services/chat_realtime_service.dart';
import 'api/api_client.dart';
import 'api/secure_token_storage.dart';
import 'repositories/post_repository.dart';
import 'repositories/user_repository.dart';
import 'repositories/media_repository.dart';
import 'repositories/moment_repository.dart';
import 'repositories/chat_repository.dart';
import 'repositories/shop_repository.dart';
import 'repositories/commerce_repositories.dart';
import 'repositories/explore_repository.dart';
import 'repositories/notification_repository.dart';
import 'repositories/payment_repository.dart';

class AppDependencies {
  AppDependencies({
    required this.authController,
    required this.userRepository,
    required this.postRepository,
    required this.mediaRepository,
    required this.momentRepository,
    required this.chatRepository,
    required this.chatRealtimeService,
    required this.shopRepository,
    required this.cartRepository,
    required this.addressRepository,
    required this.orderRepository,
    required this.paymentRepository,
    required this.exploreRepository,
    required this.notificationRepository,
    required this.pushNotificationService,
  });

  factory AppDependencies.production() {
    final storage = SecureTokenStorage();
    final client = ApiClient(tokenStorage: storage);
    final authRepository = AuthRepositoryImpl(client: client, storage: storage);
    final authController = AuthController(repository: authRepository, securityRepository: SecurityRepository(client));
    client.onSessionExpired = authController.expireSession;
    final notificationRepository = NotificationRepositoryImpl(client);
    return AppDependencies(
      authController: authController,
      userRepository: UserRepositoryImpl(client),
      postRepository: PostRepositoryImpl(client),
      mediaRepository: MediaRepositoryImpl(client),
      momentRepository: MomentRepositoryImpl(client),
      chatRepository: ChatRepositoryImpl(
        client,
        currentUserId: () => authController.currentUser?.id ?? '',
      ),
      chatRealtimeService: ChatRealtimeService(client),
      shopRepository: ShopRepositoryImpl(client),
      cartRepository: CartRepositoryImpl(client),
      addressRepository: AddressRepositoryImpl(client),
      orderRepository: OrderRepositoryImpl(client),
      paymentRepository: PaymentRepositoryImpl(client),
      exploreRepository: ExploreRepositoryImpl(client),
      notificationRepository: notificationRepository,
      pushNotificationService: PushNotificationService(notificationRepository),
    );
  }

  final AuthController authController;
  final UserRepository userRepository;
  final PostRepository postRepository;
  final MediaRepository mediaRepository;
  final MomentRepository momentRepository;
  final ChatRepository chatRepository;
  final ChatRealtimeService chatRealtimeService;
  final ShopRepository shopRepository;
  final CartRepository cartRepository;
  final AddressRepository addressRepository;
  final OrderRepository orderRepository;
  final PaymentRepository paymentRepository;
  final ExploreRepository exploreRepository;
  final NotificationRepository notificationRepository;
  final PushNotificationService pushNotificationService;
}
