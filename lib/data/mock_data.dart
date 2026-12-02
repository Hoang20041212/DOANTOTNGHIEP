import '../models/post.dart';
import '../models/story.dart';

abstract final class MockData {
  static const stories = <Story>[
    Story(name: 'Tin của bạn', avatarUrl: 'https://i.pravatar.cc/200?img=12'),
    Story(name: 'Minh Anh', avatarUrl: 'https://i.pravatar.cc/200?img=47'),
    Story(name: 'Gia Huy', avatarUrl: 'https://i.pravatar.cc/200?img=11'),
    Story(name: 'Hà My', avatarUrl: 'https://i.pravatar.cc/200?img=32'),
    Story(name: 'Bảo Long', avatarUrl: 'https://i.pravatar.cc/200?img=15'),
    Story(
      name: 'Ngọc Linh',
      avatarUrl: 'https://i.pravatar.cc/200?img=44',
      isViewed: true,
    ),
  ];

  static const posts = <Post>[
    Post(
      id: 'post_01',
      userName: 'Minh Anh',
      userHandle: '@minhanh.daily',
      avatarUrl: 'https://i.pravatar.cc/200?img=47',
      timeAgo: '12 phút',
      content:
          'Một buổi sáng thật dịu ở Đà Lạt ☕ Ai cũng nên thử dành một ngày để đi chậm lại và tận hưởng những điều nhỏ bé.',
      mediaUrl:
          'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=1200&q=85',
      mediaType: PostMediaType.image,
      likeCount: 1248,
      commentCount: 86,
      shareCount: 24,
      isVerified: true,
    ),
    Post(
      id: 'post_02',
      userName: 'The Local Studio',
      userHandle: '@thelocal.studio',
      avatarUrl: 'https://i.pravatar.cc/200?img=8',
      timeAgo: '1 giờ',
      content:
          'Bộ sưu tập linen mới đã sẵn sàng. Chất liệu nhẹ, thoáng và được hoàn thiện thủ công tại Việt Nam. ✨',
      mediaUrl:
          'https://images.unsplash.com/photo-1445205170230-053b83016050?auto=format&fit=crop&w=1200&q=85',
      mediaType: PostMediaType.video,
      likeCount: 892,
      commentCount: 42,
      shareCount: 18,
      isVerified: true,
    ),
    Post(
      id: 'post_03',
      userName: 'Gia Huy',
      userHandle: '@huyframes',
      avatarUrl: 'https://i.pravatar.cc/200?img=11',
      timeAgo: '3 giờ',
      content:
          'Góc làm việc mới của mình. Tối giản hơn một chút nhưng cảm hứng thì nhiều hơn rất nhiều.',
      mediaUrl:
          'https://images.unsplash.com/photo-1497215728101-856f4ea42174?auto=format&fit=crop&w=1200&q=85',
      mediaType: PostMediaType.image,
      likeCount: 534,
      commentCount: 31,
      shareCount: 9,
    ),
  ];
}
