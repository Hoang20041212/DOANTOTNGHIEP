import 'package:flutter/material.dart';
import '../core/repositories/repository_models.dart';
import '../core/repositories/shop_repository.dart';
import '../data/explore_controller.dart';
import '../models/product.dart';
import '../theme/app_spacing.dart';
import 'network_media.dart';
import 'user_avatar.dart';

class HomeRightSidebarReal extends StatefulWidget {
  const HomeRightSidebarReal({
    super.key,
    this.controller,
    this.shopRepository,
    this.onOpenProfile,
    this.onOpenProduct,
    this.onOpenTrend,
    this.onOpenShop,
  });
  final ExploreController? controller;
  final ShopRepository? shopRepository;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<Product>? onOpenProduct;
  final ValueChanged<String>? onOpenTrend;
  final VoidCallback? onOpenShop;
  @override
  State<HomeRightSidebarReal> createState() => _HomeRightSidebarRealState();
}

class _HomeRightSidebarRealState extends State<HomeRightSidebarReal> {
  List<Product> products = const [];
  bool loading = false;
  String? productError;
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(refresh);
    loadProducts();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> loadProducts() async {
    final repo = widget.shopRepository;
    if (repo == null) return;
    setState(() => loading = true);
    try {
      products = (await repo.getProducts(
        const ProductQuery(sort: 'popular'),
      )).items.take(3).toList();
      productError = null;
    } catch (_) {
      products = const [];
      productError = 'Không thể tải sản phẩm';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final explore = widget.controller;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        title(context, Icons.trending_up_rounded, 'Xu hướng'),
        if (explore?.isLoading == true && explore!.topics.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (explore?.error != null && explore!.topics.isEmpty)
          TextButton.icon(
            onPressed: explore.load,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          )
        else if (explore == null || explore.topics.isEmpty)
          const Empty('Chưa có xu hướng từ dữ liệu hiện tại')
        else
          ...explore.topics.map(
            (x) => ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('#${x.name}'),
              subtitle: Text(x.postCount),
              onTap: () => widget.onOpenTrend?.call(x.name),
            ),
          ),
        const Divider(height: 32),
        title(context, Icons.person_add_alt_1_rounded, 'Gợi ý cho bạn'),
        if (explore == null || explore.creators.isEmpty)
          const Empty('Chưa có gợi ý phù hợp')
        else
          ...explore.creators.map(
            (x) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => widget.onOpenProfile?.call(x.userId),
                    child: UserAvatar(imageUrl: x.avatarUrl, size: 38),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: InkWell(
                      onTap: () => widget.onOpenProfile?.call(x.userId),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            x.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            x.handle,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () => explore.toggleFollow(x),
                    child: const Text('Theo dõi'),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 32),
        title(context, Icons.local_mall_outlined, 'Khám phá Shop'),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (productError != null)
          TextButton.icon(
            onPressed: loadProducts,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử tải lại sản phẩm'),
          )
        else if (products.isEmpty)
          const Empty('Chưa có sản phẩm phù hợp')
        else
          ...products.map(
            (x) => ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => widget.onOpenProduct?.call(x),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 48,
                  child: NetworkMedia(url: x.imageUrl),
                ),
              ),
              title: Text(x.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${x.price}đ'),
            ),
          ),
        if (widget.onOpenShop != null)
          TextButton(
            onPressed: widget.onOpenShop,
            child: const Text('Xem thêm sản phẩm'),
          ),
      ],
    );
  }

  Widget title(BuildContext c, IconData icon, String text) => Row(
    children: [
      Icon(icon, color: Theme.of(c).colorScheme.primary),
      const SizedBox(width: AppSpacing.sm),
      Text(
        text,
        style: Theme.of(
          c,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Text(text, style: Theme.of(c).textTheme.bodySmall),
  );
}
