import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../core/cart.dart';
import '../core/routes.dart';
import '../core/store_product.dart';
import '../providers/cart_provider.dart';
import '../providers/store_products_provider.dart';
import '../widgets/twrxa_header.dart';

const _background = Color(0xFF080B09);
const _panel = Color(0xFF111613);
const _accent = Color(0xFF39FF14);
const _muted = Color(0xFF9BA69E);
const _line = Color(0xFF28312B);
const _unmappedSwatch = Color(0xFF727A75);
const _recommendedCardWidth = 188.0;
const _recommendedCardSpacing = 14.0;

Color? _swatchColor(String? hex) {
  if (hex == null) return null;
  final match = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(hex);
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({
    required this.productId,
    super.key,
  });

  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  String? _selectedVariant;
  String? _selectedColor;
  String? _selectedSize;
  PageController? _galleryPageController;
  final ScrollController _recommendedScrollController = ScrollController();
  int _quantity = 1;
  int _activeImage = 0;
  bool _addingToCart = false;
  bool _quantityInputValid = true;
  bool _canScrollRecommendedBack = false;
  bool _canScrollRecommendedForward = true;
  final _quantityController = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _recommendedScrollController.addListener(_syncRecommendedScrollButtons);
  }

  @override
  void dispose() {
    _galleryPageController?.dispose();
    _recommendedScrollController
      ..removeListener(_syncRecommendedScrollButtons)
      ..dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _syncRecommendedScrollButtons() {
    if (!mounted || !_recommendedScrollController.hasClients) return;
    final position = _recommendedScrollController.position;
    final canScrollBack = position.pixels > 1;
    final canScrollForward = position.pixels < position.maxScrollExtent - 1;
    if (canScrollBack != _canScrollRecommendedBack ||
        canScrollForward != _canScrollRecommendedForward) {
      setState(() {
        _canScrollRecommendedBack = canScrollBack;
        _canScrollRecommendedForward = canScrollForward;
      });
    }
  }

  void _scrollRecommendedProducts(bool forward) {
    if (!_recommendedScrollController.hasClients) return;
    final position = _recommendedScrollController.position;
    const distance = _recommendedCardWidth + _recommendedCardSpacing;
    final target = (position.pixels + (forward ? distance : -distance))
        .clamp(0.0, position.maxScrollExtent)
        .toDouble();
    _recommendedScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  List<String> _galleryImagesForSelection(
    StoreProduct product, {
    required String? color,
    required String? size,
  }) {
    for (final variantId in _variantIdsForSelection(product, color, size)) {
      final variantImages = product.imagesForVariantId(variantId);
      if (product.frontImageIndexForVariantId(
            variantId,
            sourceImages: variantImages,
          ) !=
          null) {
        return variantImages;
      }
    }
    return product.imagesForColor(color);
  }

  List<int> _variantIdsForSelection(
    StoreProduct product,
    String? color,
    String? size,
  ) {
    final variantIds = <int>[];
    final selectedVariantId =
        product.printifyVariantIdForColor(color, size: size);
    if (selectedVariantId != null) variantIds.add(selectedVariantId);
    for (final variantId in product.printifyVariantIdsForColor(color)) {
      if (!variantIds.contains(variantId)) variantIds.add(variantId);
    }
    return variantIds;
  }

  int _getTargetImageIndex(
    StoreProduct product, {
    required String? color,
    required String? size,
    required List<String> images,
  }) {
    for (final variantId in _variantIdsForSelection(product, color, size)) {
      final index = product.frontImageIndexForVariantId(
        variantId,
        sourceImages: images,
      );
      if (index != null) return index;
    }
    return 0;
  }

  void _selectColor(String color, StoreProduct product) {
    final sizes = product.sizeOptionsForColor(color);
    final size = sizes.contains(_selectedSize)
        ? _selectedSize
        : sizes.contains('M')
            ? 'M'
            : sizes.isEmpty
                ? null
                : sizes.first;
    _selectGalleryVariant(product, color: color, size: size);
  }

  void _selectSize(String size, StoreProduct product) {
    _selectGalleryVariant(
      product,
      color: _resolvedColor(product),
      size: size,
    );
  }

  void _selectGalleryVariant(
    StoreProduct product, {
    required String? color,
    required String? size,
  }) {
    final activeImages = _galleryImagesForSelection(
      product,
      color: color,
      size: size,
    );
    final targetImage = _getTargetImageIndex(
      product,
      color: color,
      size: size,
      images: activeImages,
    );

    setState(() {
      _selectedColor = color;
      _selectedSize = size;
      _activeImage = targetImage;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _galleryPageController;
      if (!mounted || controller == null || !controller.hasClients) return;
      if (activeImages.isEmpty) return;
      controller.animateToPage(
        targetImage,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _showBag() {
    Navigator.of(context).pushNamed(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final firestore = ref.watch(storeProductsFirestoreProvider);
    final cartState = ref.watch(cartProvider);
    final cart = cartState.value;
    final bagLabel = cartState.hasError
        ? 'BAG !'
        : cart == null
            ? 'BAG …'
            : 'BAG ${cart.itemCount}';
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            TwrxaHeader(
              bagLabel: bagLabel,
              onBag: _showBag,
              onNewDrop: () => Navigator.of(context).pushNamed(Routes.home),
              onApparel: () => Navigator.of(context).pushNamed(Routes.home),
              onAccessories: () => Navigator.of(context).pushNamed(Routes.home),
              onSearch: () => Navigator.of(context).pushNamed(Routes.home),
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: widget.productId.isEmpty
                  ? const _ProductStateMessage(
                      message: 'This product link is missing its product ID.',
                    )
                  : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: firestore
                          .collection('products')
                          .doc(widget.productId)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const _ProductStateMessage(
                            message:
                                'Could not load this product. Please try again.',
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(color: _accent),
                          );
                        }
                        if (!snapshot.data!.exists) {
                          return const _ProductStateMessage(
                            message: 'This product is no longer available.',
                          );
                        }

                        late final StoreProduct product;
                        try {
                          product = StoreProduct.fromSnapshot(snapshot.data!);
                        } on FormatException catch (error) {
                          debugPrint(
                              '[twrxa] Invalid product document: $error');
                          return const _ProductStateMessage(
                            message:
                                'This product has incomplete catalog information.',
                          );
                        }
                        return _buildProduct(context, product);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProduct(BuildContext context, StoreProduct product) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final color = _resolvedColor(product);
        final size = _resolvedSize(product);
        final activeImages = _galleryImagesForSelection(
          product,
          color: color,
          size: size,
        );
        final initialImage = _getTargetImageIndex(
          product,
          color: color,
          size: size,
          images: activeImages,
        );
        if (_galleryPageController == null) {
          _galleryPageController = PageController(initialPage: initialImage);
          _activeImage = initialImage;
        }
        final gallery = _gallery(
          product,
          activeImages,
          height: wide ? 560 : (constraints.maxWidth * 1.05).clamp(300, 540),
          showDesktopControls: wide,
        );
        final information = _productInformation(product);
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: wide ? 48 : 22,
            vertical: 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: gallery),
                        const SizedBox(width: 64),
                        Expanded(flex: 5, child: information),
                      ],
                    )
                  else ...[
                    gallery,
                    const SizedBox(height: 32),
                    information,
                  ],
                  const SizedBox(height: 64),
                  _recommendedProducts(product),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _gallery(
    StoreProduct product,
    List<String> activeImages, {
    required double height,
    required bool showDesktopControls,
  }) {
    if (activeImages.isEmpty) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _line),
        ),
        child: Icon(product.icon, size: 96, color: product.artColor),
      );
    }

    return Column(
      key: const ValueKey('product-image-gallery'),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                height: height,
                child: PageView.builder(
                  key: const ValueKey('product-carousel'),
                  controller: _galleryPageController!,
                  itemCount: activeImages.length,
                  onPageChanged: (index) =>
                      setState(() => _activeImage = index),
                  itemBuilder: (context, index) => SizedBox.expand(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) =>
                          FadeTransition(opacity: animation, child: child),
                      child: Image.network(
                        key: ValueKey('product-image-${activeImages[index]}'),
                        activeImages[index],
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            color: _panel,
                            alignment: Alignment.center,
                            child:
                                const CircularProgressIndicator(color: _accent),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: _panel,
                          alignment: Alignment.center,
                          child: Icon(
                            product.icon,
                            size: 72,
                            color: product.artColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (showDesktopControls && activeImages.length > 1) ...[
                Positioned(
                  left: 16,
                  child: _galleryArrow(
                    key: const ValueKey('product-gallery-previous'),
                    tooltip: 'Previous product image',
                    icon: Icons.chevron_left_rounded,
                    onPressed: _activeImage > 0
                        ? () => _galleryPageController!.previousPage(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeInOutCubic,
                            )
                        : null,
                  ),
                ),
                Positioned(
                  right: 16,
                  child: _galleryArrow(
                    key: const ValueKey('product-gallery-next'),
                    tooltip: 'Next product image',
                    icon: Icons.chevron_right_rounded,
                    onPressed: _activeImage < activeImages.length - 1
                        ? () => _galleryPageController!.nextPage(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeInOutCubic,
                            )
                        : null,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (activeImages.length > 1) ...[
          const SizedBox(height: 12),
          AnimatedSmoothIndicator(
            activeIndex: activeImages.length > 1
                ? ((_activeImage.clamp(0, activeImages.length - 1) *
                        6 /
                        (activeImages.length - 1))
                    .round())
                : 0,
            count: activeImages.length > 7 ? 7 : activeImages.length,
            effect: const ExpandingDotsEffect(
              activeDotColor: _accent,
              dotColor: Color(0xFF546057),
              dotHeight: 5,
              dotWidth: 5,
              expansionFactor: 1.5,
              spacing: 9,
            ),
          ),
        ],
      ],
    );
  }

  Widget _galleryArrow({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return IconButton.filled(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.72),
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.black.withValues(alpha: 0.45),
        disabledForegroundColor: Colors.white54,
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 24),
    );
  }

  Widget _productInformation(StoreProduct product) {
    final keys = product.variantKeys.where((key) => key != 'default').toList();
    final variant = _resolvedVariant(product);
    final selectedMatrixVariant = _resolvedMatrixVariant(product);
    final unitAmount =
        selectedMatrixVariant?.unitAmount ?? product.unitAmountFor(variant);
    final hasVariants =
        product.variantMatrix.isNotEmpty || product.printifyVariants.isNotEmpty;
    final purchasable = product.active && hasVariants;
    final colorOptions = product.colorOptions;
    final sizeOptions = product.sizeOptionsForColor(_resolvedColor(product));
    final onlySizeKeys = keys.isNotEmpty &&
        keys.every((key) => const {
              'XXS',
              'XS',
              'S',
              'M',
              'L',
              'XL',
              '2XL',
              '3XL',
              '4XL',
              '5XL',
            }.contains(key.toUpperCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            product.category.toUpperCase(),
            style: const TextStyle(
              color: _accent,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.8,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          product.name,
          style: const TextStyle(
            fontSize: 29,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _formatPrice(product, unitAmount),
          key: const ValueKey('product-detail-price'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (product.variantMatrix.isNotEmpty) ...[
          if (colorOptions.isNotEmpty) ...[
            const SizedBox(height: 30),
            Text(
              'Color: ${_resolvedColor(product)}',
              key: const ValueKey('product-color-label'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                for (final color in colorOptions)
                  _colorSwatch(
                    product,
                    color,
                    enabled: purchasable && colorOptions.length > 1,
                  ),
              ],
            ),
          ],
          if (sizeOptions.isNotEmpty) ...[
            const SizedBox(height: 26),
            Text(
              'Size: ${_resolvedSize(product)}',
              key: const ValueKey('product-size-label'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in sizeOptions)
                  _sizeOptionButton(
                    size,
                    selected: _resolvedSize(product) == size,
                    onPressed:
                        purchasable ? () => _selectSize(size, product) : null,
                  ),
              ],
            ),
          ],
        ] else if (keys.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(
            onlySizeKeys ? 'Size: $variant' : 'Select option: $variant',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in keys)
                if (onlySizeKeys)
                  _sizeOptionButton(
                    key,
                    selected: variant == key,
                    onPressed: purchasable
                        ? () => setState(() => _selectedVariant = key)
                        : null,
                  )
                else
                  ChoiceChip(
                    key: ValueKey('product-variant-$key'),
                    label: Text(key),
                    selected: variant == key,
                    onSelected: purchasable
                        ? (_) => setState(() => _selectedVariant = key)
                        : null,
                    selectedColor: _accent,
                    backgroundColor: const Color(0xFF1A211D),
                    side: BorderSide(color: variant == key ? _accent : _line),
                    labelStyle: TextStyle(
                      color: variant == key ? _background : Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton(
              key: const ValueKey('product-size-guide'),
              onPressed: () => _showSizeGuide(product),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text(
                'Size guide',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('product-care-guide'),
              onPressed: _showCareInstructions,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.local_laundry_service_outlined, size: 17),
              label: const Text('Taking Care of the Item'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (context, constraints) {
            const quantityLabel = Text(
              'QUANTITY',
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            );
            final controls = Row(
              key: const ValueKey('product-quantity-controls'),
              mainAxisSize: MainAxisSize.min,
              children: [
                _quantityButton(
                  icon: Icons.remove_rounded,
                  label: 'Decrease quantity',
                  onPressed:
                      _quantity > 1 ? () => _setQuantity(_quantity - 1) : null,
                ),
                SizedBox(
                  width: 58,
                  child: TextField(
                    key: const ValueKey('product-quantity'),
                    controller: _quantityController,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: _onQuantityChanged,
                    onEditingComplete: _commitQuantityInput,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                _quantityButton(
                  icon: Icons.add_rounded,
                  label: 'Increase quantity',
                  onPressed: _quantity < maxCartLineQuantity
                      ? () => _setQuantity(_quantity + 1)
                      : null,
                ),
              ],
            );

            if (constraints.maxWidth < 380) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  quantityLabel,
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: controls,
                  ),
                ],
              );
            }

            return Row(
              children: [
                const Expanded(child: quantityLabel),
                controls,
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        _HoverScale(
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              key: const ValueKey('product-add-to-cart'),
              onPressed: !purchasable || _addingToCart || !_quantityInputValid
                  ? null
                  : () => _addToCart(product, variant, selectedMatrixVariant),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _background,
                disabledBackgroundColor: const Color(0xFF39423C),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              child: _addingToCart
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _background,
                      ),
                    )
                  : Text(purchasable ? 'ADD TO CART' : 'CURRENTLY UNAVAILABLE'),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Secure checkout · Made to order',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        const SizedBox(height: 34),
        const Text(
          'About the product',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          product.description.isEmpty
              ? 'Made for everyday wear and long nights out.'
              : product.description,
          style: const TextStyle(color: _muted, height: 1.65),
        ),
      ],
    );
  }

  Widget _colorSwatch(
    StoreProduct product,
    String color, {
    required bool enabled,
  }) {
    final selected = _resolvedColor(product) == color;
    final colorData = product.colorSwatchFor(color);
    final swatch = _swatchColor(colorData?.hex);
    final fallbackColor = swatch ?? _unmappedSwatch;
    final imageUrl = colorData != null && colorData.images.isNotEmpty
        ? colorData.images.first
        : null;
    final isUnmapped = imageUrl == null && swatch == null;
    return _HoverScale(
      scale: 1.08,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: isUnmapped ? 'Color: $color, not mapped' : 'Color: $color',
            button: enabled,
            selected: selected,
            child: InkWell(
              key: ValueKey('product-color-$color'),
              onTap: enabled ? () => _selectColor(color, product) : null,
              customBorder: const CircleBorder(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? _accent : _line,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: _accent.withValues(alpha: 0.38),
                            blurRadius: 9,
                            spreadRadius: 1,
                          ),
                        ]
                      : const [],
                ),
                child: ClipOval(
                  key: ValueKey('product-color-swatch-$color'),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        key: ValueKey('product-color-fallback-$color'),
                        color: fallbackColor,
                      ),
                      if (imageUrl != null)
                        Image.network(
                          imageUrl,
                          key: ValueKey('product-color-image-$color'),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              ColoredBox(color: fallbackColor),
                        ),
                      if (selected)
                        Center(
                          child: Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: fallbackColor.computeLuminance() > 0.55
                                ? Colors.black
                                : Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (isUnmapped)
            SizedBox(
              width: 72,
              child: Text(
                color,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sizeOptionButton(
    String size, {
    required bool selected,
    required VoidCallback? onPressed,
  }) =>
      _HoverScale(
        scale: 1.04,
        child: SizedBox(
          width: 52,
          height: 42,
          child: OutlinedButton(
            key: ValueKey('product-size-$size'),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              side: BorderSide(
                color: selected ? Colors.white : _line,
                width: selected ? 2 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            child: Text(
              size,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );

  Widget _recommendedProducts(StoreProduct product) {
    final catalog = ref.watch(storeProductsProvider);
    final List<StoreProduct> products = catalog.hasValue
        ? catalog.value ?? const <StoreProduct>[]
        : const <StoreProduct>[];
    final recommended = products
        .where((candidate) => candidate.id != product.id)
        .take(12)
        .toList(growable: false);
    if (recommended.isEmpty) return const SizedBox.shrink();

    return _RecommendedProductsCarousel(
      products: recommended,
      controller: _recommendedScrollController,
      canScrollBackward: _canScrollRecommendedBack,
      canScrollForward: _canScrollRecommendedForward,
      onScroll: _scrollRecommendedProducts,
      onMetricsChanged: _syncRecommendedScrollButtons,
      onProductTap: (item) =>
          Navigator.of(context).pushNamed(Routes.productDetailPath(item.id)),
    );
  }

  void _showSizeGuide(StoreProduct product) {
    final isHoodie = {
          'HOODIES',
          'HOODIE',
          'SWEATSHIRT',
          'SWEATSHIRTS',
        }.contains(product.category.toUpperCase()) ||
        product.name.toUpperCase().contains('HOODIE') ||
        product.name.toUpperCase().contains('SWEATSHIRT');
    final sizeGuideAsset = isHoodie
        ? 'assets/images/hoodie-size-guide.png'
        : 'assets/images/size-guide.png';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Size Grid'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Measure a garment flat and compare it with the product-specific size chart. Printify measurements vary by style.',
                  style: TextStyle(color: _muted, height: 1.5),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Image.asset(
                      sizeGuideAsset,
                      key: const ValueKey('product-size-guide-image'),
                      fit: BoxFit.contain,
                      semanticLabel: isHoodie
                          ? 'Hoodie size measurement diagram'
                          : 'T-shirt size measurement diagram',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'A  Chest width, measured across the garment\nB  Body length, from shoulder to hem',
                  style: TextStyle(color: Colors.white, height: 1.6),
                ),
                const SizedBox(height: 14),
                Text(
                  'Available sizes: ${product.sizeOptions.isEmpty ? 'See product options' : product.sizeOptions.join(' · ')}',
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }

  void _showCareInstructions() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Taking Care of the Item'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _CareInstruction(
                icon: Icons.water_drop_outlined,
                text: 'Wash inside out in cold water with similar colors.',
              ),
              _CareInstruction(
                icon: Icons.local_laundry_service_outlined,
                text: 'Use a gentle cycle and mild detergent.',
              ),
              _CareInstruction(
                icon: Icons.block_outlined,
                text: 'Do not bleach or dry clean.',
              ),
              _CareInstruction(
                icon: Icons.air_outlined,
                text:
                    'Tumble dry on low or hang to dry. Avoid ironing directly over the print.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }

  void _setQuantity(int value) {
    final bounded = value.clamp(1, maxCartLineQuantity).toInt();
    setState(() {
      _quantity = bounded;
      _quantityInputValid = true;
      _quantityController.text = '$bounded';
      _quantityController.selection = TextSelection.collapsed(
        offset: _quantityController.text.length,
      );
    });
  }

  void _onQuantityChanged(String value) {
    final parsed = int.tryParse(value);
    if (parsed == null) {
      setState(() => _quantityInputValid = false);
    } else if (parsed < 1) {
      _setQuantity(1);
    } else if (parsed > maxCartLineQuantity) {
      _setQuantity(maxCartLineQuantity);
    } else {
      setState(() {
        _quantity = parsed;
        _quantityInputValid = true;
      });
    }
  }

  void _commitQuantityInput() {
    if (!_quantityInputValid) _setQuantity(_quantity);
    FocusScope.of(context).unfocus();
  }

  Widget _quantityButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon),
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: _line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );

  String? _resolvedVariant(StoreProduct product) {
    final keys = product.variantKeys;
    if (keys.isEmpty || (keys.length == 1 && keys.single == 'default')) {
      return keys.contains('default') ? 'default' : null;
    }
    if (keys.contains(_selectedVariant)) return _selectedVariant;
    return keys.firstWhere((key) => key != 'default', orElse: () => keys.first);
  }

  String? _resolvedColor(StoreProduct product) {
    final colors = product.colorOptions;
    if (colors.isEmpty) return null;
    return colors.contains(_selectedColor) ? _selectedColor : colors.first;
  }

  String? _resolvedSize(StoreProduct product) {
    final sizes = product.sizeOptionsForColor(_resolvedColor(product));
    if (sizes.isEmpty) return null;
    if (sizes.contains(_selectedSize)) return _selectedSize;
    return sizes.contains('M') ? 'M' : sizes.first;
  }

  StoreProductVariant? _resolvedMatrixVariant(StoreProduct product) {
    if (product.variantMatrix.isEmpty) return null;
    return product.resolveVariant(
      color: _resolvedColor(product),
      size: _resolvedSize(product),
    );
  }

  String _formatPrice(StoreProduct product, int amount) =>
      NumberFormat.simpleCurrency(name: product.currency.toUpperCase())
          .format(amount / 100);

  Future<void> _addToCart(
    StoreProduct product,
    String? variant,
    StoreProductVariant? selectedMatrixVariant,
  ) async {
    setState(() => _addingToCart = true);
    try {
      final item = CartItem(
        productId: product.id,
        name: product.name,
        unitAmount:
            selectedMatrixVariant?.unitAmount ?? product.unitAmountFor(variant),
        quantity: _quantity,
        currency: product.currency,
        variant: selectedMatrixVariant?.label ??
            (variant == 'default' ? null : variant),
        variantId: selectedMatrixVariant?.printifyVariantId,
      );
      final cart = await ref.read(cartProvider.future);
      if (cart.quantityFor(item) + item.quantity > maxCartLineQuantity) {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Maximum quantity is 20 per item.'),
              ),
            );
        }
        return;
      }
      await ref.read(cartProvider.notifier).addItem(item);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${product.name} added to your cart.'),
            action: SnackBarAction(
              label: 'BACK TO SHOP',
              onPressed: () => Navigator.of(context).pushNamed(Routes.home),
            ),
          ),
        );
    } catch (error, stackTrace) {
      debugPrint('[twrxa] Could not add product to cart: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not add this item. Please try again.'),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _addingToCart = false);
    }
  }
}

class _CareInstruction extends StatelessWidget {
  const _CareInstruction({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: _accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: Colors.white, height: 1.45),
              ),
            ),
          ],
        ),
      );
}

class _HoverScale extends StatefulWidget {
  const _HoverScale({required this.child, this.scale = 1.025});

  final Widget child;
  final double scale;

  @override
  State<_HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<_HoverScale> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedScale(
        scale: _hovered ? widget.scale : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: _accent.withValues(alpha: 0.16),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : const [],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _ProductStateMessage extends StatelessWidget {
  const _ProductStateMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inventory_2_outlined, color: _muted, size: 42),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, height: 1.5),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: () => Navigator.of(context).pushNamed(Routes.home),
                child: const Text('BACK TO SHOP'),
              ),
            ],
          ),
        ),
      );
}

class _RecommendedProductsCarousel extends StatelessWidget {
  const _RecommendedProductsCarousel({
    required this.products,
    required this.controller,
    required this.canScrollBackward,
    required this.canScrollForward,
    required this.onScroll,
    required this.onMetricsChanged,
    required this.onProductTap,
  });

  final List<StoreProduct> products;
  final ScrollController controller;
  final bool canScrollBackward;
  final bool canScrollForward;
  final ValueChanged<bool> onScroll;
  final VoidCallback onMetricsChanged;
  final ValueChanged<StoreProduct> onProductTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recommended for purchase',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 258,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 900;
              return Row(
                children: [
                  if (desktop)
                    _navigationButton(
                      key: const ValueKey('recommended-carousel-previous'),
                      tooltip: 'Scroll recommended products left',
                      icon: Icons.chevron_left_rounded,
                      enabled: canScrollBackward,
                      onPressed: () => onScroll(false),
                    ),
                  if (desktop) const SizedBox(width: 8),
                  Expanded(
                    child: NotificationListener<ScrollMetricsNotification>(
                      onNotification: (_) {
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => onMetricsChanged(),
                        );
                        return false;
                      },
                      child: Listener(
                        onPointerSignal: (event) {
                          if (event is! PointerScrollEvent ||
                              !controller.hasClients) {
                            return;
                          }
                          final delta = event.scrollDelta.dy != 0
                              ? event.scrollDelta.dy
                              : event.scrollDelta.dx;
                          if (delta != 0) onScroll(delta > 0);
                        },
                        child: ListView.separated(
                          key: const ValueKey('recommended-products-list'),
                          controller: controller,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          clipBehavior: Clip.none,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          itemCount: products.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: _recommendedCardSpacing),
                          itemBuilder: (context, index) {
                            final product = products[index];
                            return _RecommendedProductCard(
                              product: product,
                              onTap: () => onProductTap(product),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  if (desktop) const SizedBox(width: 8),
                  if (desktop)
                    _navigationButton(
                      key: const ValueKey('recommended-carousel-next'),
                      tooltip: 'Scroll recommended products right',
                      icon: Icons.chevron_right_rounded,
                      enabled: canScrollForward,
                      onPressed: () => onScroll(true),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _navigationButton({
    required Key key,
    required String tooltip,
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return IconButton.filled(
      key: key,
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF1A211D),
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF111613),
        disabledForegroundColor: _muted,
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 24),
    );
  }
}

class _RecommendedProductCard extends StatefulWidget {
  const _RecommendedProductCard({
    required this.product,
    required this.onTap,
  });

  final StoreProduct product;
  final VoidCallback onTap;

  @override
  State<_RecommendedProductCard> createState() =>
      _RecommendedProductCardState();
}

class _RecommendedProductCardState extends State<_RecommendedProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final hasHoverImage = product.images.length > 1;
    final showingHoverImage = _hovered && hasHoverImage;

    return SizedBox(
      width: _recommendedCardWidth,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: Material(
          color: _panel,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('recommended-product-${product.id}'),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: product.images.isNotEmpty
                        ? Image.network(
                            key: ValueKey(
                              'recommended-image-${product.id}-${showingHoverImage ? 'hover' : 'primary'}',
                            ),
                            product.images[showingHoverImage ? 1 : 0],
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              product.icon,
                              size: 52,
                              color: product.artColor,
                            ),
                          )
                        : Icon(
                            key: ValueKey(
                                'recommended-image-${product.id}-fallback'),
                            product.icon,
                            size: 52,
                            color: product.artColor,
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        NumberFormat.simpleCurrency(
                          name: product.currency.toUpperCase(),
                        ).format(product.price / 100),
                        style: const TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
