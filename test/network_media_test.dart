import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/widgets/network_media.dart';

void main() {
  test('adds bounded Cloudinary delivery transforms', () {
    expect(
      NetworkMedia.optimizedUrl(
        'https://res.cloudinary.com/demo/image/upload/lume/post.jpg',
        width: 960,
        height: 720,
      ),
      'https://res.cloudinary.com/demo/image/upload/'
      'f_auto,q_auto,c_limit,w_960,h_720/lume/post.jpg',
    );
  });

  test('leaves non-Cloudinary media URLs unchanged', () {
    const url = 'https://images.example.com/original.jpg';
    expect(NetworkMedia.optimizedUrl(url, width: 480), url);
  });
}
