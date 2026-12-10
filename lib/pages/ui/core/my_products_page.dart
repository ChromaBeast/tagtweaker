import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/controllers/favourites_controller.dart';
import 'package:tag_tweaker/controllers/my_products_controller.dart';
import 'package:tag_tweaker/models/product_model.dart';
import 'package:tag_tweaker/pages/ui/product_form_page.dart';
import 'package:tag_tweaker/pages/ui/product_page.dart';
import 'package:tag_tweaker/themes/neo_brutal_theme.dart';
import 'package:tag_tweaker/utils/money.dart';
import 'package:tag_tweaker/widgets/common/app_background.dart';
import 'package:tag_tweaker/widgets/custom_network_image.dart';

/// The merchant's own products: add, edit, delete, and put them in a quote.
class MyProductsPage extends StatelessWidget {
  const MyProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<MyProductsController>();

    return Scaffold(
      backgroundColor: NeoBrutalColors.background,
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: controller.watchProducts(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const _Message(
                          'Could not load your products.\nCheck your '
                          'connection and reopen this tab.',
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: NeoBrutalColors.lime,
                          ),
                        );
                      }
                      final products = snapshot.data!;
                      if (products.isEmpty) return const _EmptyProducts();
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 180),
                        itemCount: products.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 20),
                        itemBuilder: (context, i) =>
                            _ProductTile(product: products[i]),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton.extended(
          key: const Key('addProduct'),
          onPressed: () => Get.to(() => const ProductFormPage()),
          backgroundColor: NeoBrutalColors.lime,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: NeoBrutalColors.black, width: 2),
          ),
          icon: const Icon(Icons.add, color: NeoBrutalColors.black),
          label: Text(
            'ADD PRODUCT',
            style: NeoBrutalTheme.heading.copyWith(
              color: NeoBrutalColors.black,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: NeoBrutalColors.white, width: 4),
        ),
      ),
      child: Text(
        'MY\nPRODUCTS',
        style: NeoBrutalTheme.heading.copyWith(
          fontSize: 28,
          shadows: const [
            Shadow(offset: Offset(2, 2), color: NeoBrutalColors.lime),
          ],
        ),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Product product;

  const _ProductTile({required this.product});

  @override
  Widget build(BuildContext context) {
    final favourites = Get.find<FavouritesController>();

    return Container(
      decoration: NeoBrutalTheme.brutalBox(
        color: NeoBrutalColors.white,
        borderColor: NeoBrutalColors.black,
        shadowColor: NeoBrutalColors.lime,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            key: Key('openProduct_${product.id}'),
            onTap: () => Get.to(() => ProductPage(product: product)),
            child: Row(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    border: Border(
                      right: BorderSide(color: NeoBrutalColors.black, width: 3),
                    ),
                  ),
                  child: CustomNetworkImage(
                    product.thumbnail,
                    fit: BoxFit.contain,
                    errorWidget: const Icon(
                      Icons.image_outlined,
                      color: NeoBrutalColors.lightGrey,
                      size: 32,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: NeoBrutalTheme.heading.copyWith(
                            fontSize: 16,
                            height: 1.1,
                            color: NeoBrutalColors.black,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '₹${formatMoney(product.price)}',
                          style: NeoBrutalTheme.mono.copyWith(
                            fontSize: 15,
                            color: NeoBrutalColors.purple,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.category.toUpperCase(),
                          style: NeoBrutalTheme.body.copyWith(
                            fontSize: 11,
                            color: NeoBrutalColors.lightGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: NeoBrutalColors.black, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Obx(() {
                    final inQuote = favourites.isFavourite(product.id);
                    return _TileAction(
                      key: Key('quoteToggle_${product.id}'),
                      icon: inQuote ? Icons.check_circle : Icons.add_circle,
                      label: inQuote ? 'IN QUOTE' : 'ADD TO QUOTE',
                      color: inQuote
                          ? NeoBrutalColors.lime
                          : NeoBrutalColors.white,
                      onTap: () => favourites.toggleFavourite(product),
                    );
                  }),
                ),
                Container(width: 3, height: 48, color: NeoBrutalColors.black),
                Expanded(
                  child: _TileAction(
                    key: Key('editProduct_${product.id}'),
                    icon: Icons.edit_outlined,
                    label: 'EDIT',
                    color: NeoBrutalColors.white,
                    onTap: () =>
                        Get.to(() => ProductFormPage(existing: product)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TileAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _TileAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        color: color,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: NeoBrutalColors.black),
            const SizedBox(width: 8),
            Text(
              label,
              style: NeoBrutalTheme.heading.copyWith(
                fontSize: 12,
                color: NeoBrutalColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyProducts extends StatelessWidget {
  const _EmptyProducts();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'NO PRODUCTS YET',
              style: NeoBrutalTheme.heading.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 12),
            Text(
              'Add the items you sell, then put them in a quote with your own '
              'prices. Only you can see them.',
              textAlign: TextAlign.center,
              style: NeoBrutalTheme.body.copyWith(
                color: NeoBrutalColors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              key: const Key('addFirstProduct'),
              onTap: () => Get.to(() => const ProductFormPage()),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                alignment: Alignment.center,
                decoration: NeoBrutalTheme.brutalBox(
                  color: NeoBrutalColors.lime,
                  borderColor: NeoBrutalColors.black,
                  shadowColor: NeoBrutalColors.white,
                  shadowOffset: 4,
                ),
                child: Text(
                  'ADD YOUR FIRST PRODUCT',
                  style: NeoBrutalTheme.heading.copyWith(
                    fontSize: 14,
                    color: NeoBrutalColors.black,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String text;

  const _Message(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: NeoBrutalTheme.body.copyWith(
            color: NeoBrutalColors.white.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }
}
