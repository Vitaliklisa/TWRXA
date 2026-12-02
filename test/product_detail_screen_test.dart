import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twrxa/core/store_product.dart';
import 'package:twrxa/main.dart';
import 'package:twrxa/providers/app_providers.dart';
import 'package:twrxa/providers/cart_provider.dart';
import 'package:twrxa/providers/store_products_provider.dart';
import 'package:twrxa/services/cart_repository.dart'
    show CartRepository, guestCartStorageKey;

void main() {
  test('Printify HTML descriptions are reduced to safe plain text', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('products').doc('html-product').set({
      'active': true,
      'name': 'HTML Product',
      'category': 'T-SHIRTS',
      'description':
          '<p>First<br>second</p><script>alert("bad")</script><iframe src="https://bad.example">frame</iframe><style>body{display:none}</style><a onclick="run()" href="javascript&#58;alert(1)">link</a>&lt;em&gt;plain&lt;/em&gt;',
      'price': 2500,
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
    });

    final product = StoreProduct.fromSnapshot(
      await firestore.collection('products').doc('html-product').get(),
    );

    expect(product.description, 'First\nsecond\nlinkplain');
    expect(product.description, isNot(contains('<')));
    expect(product.description, isNot(contains('javascript:')));
    expect(product.description, isNot(contains('alert')));
    expect(product.description, isNot(contains('display:none')));
  });

  test(
      'legacy numeric Printify option IDs are not exposed as color or size labels',
      () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('products').doc('numeric-options').set({
      'active': true,
      'name': 'Numeric Options Tee',
      'category': 'T-SHIRTS',
      'price': 2500,
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
      'printifyVariants': {'13 / 874': 101},
      'printifyVariantPrices': {'13 / 874': 2500},
      'variantMatrix': [
        {
          'variantKey': '13 / 874',
          'color': '13',
          'size': '874',
          'printifyVariantId': 101,
          'unitAmount': 2500,
        },
      ],
    });

    final product = StoreProduct.fromSnapshot(
      await firestore.collection('products').doc('numeric-options').get(),
    );

    expect(product.colorOptions, isEmpty);
    expect(product.sizeOptions, isEmpty);
    expect(product.variantKeys, isEmpty);
  });

  test('Printify mockup images resolve from the selected variant ID', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('products').doc('mockup-variant').set({
      'active': true,
      'name': 'Mockup Variant Tee',
      'category': 'T-SHIRTS',
      'price': 2500,
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
      'images': [
        'https://images.example.com/mockup/tee/38192/back.png?camera_label=back',
        'https://images.example.com/mockup/tee/38192/front.png?camera_label=front',
        'https://images.example.com/mockup/tee/38193/front.png?camera_label=front',
      ],
      'printifyVariants': {'Black / L': 38192},
    });

    final product = StoreProduct.fromSnapshot(
      await firestore.collection('products').doc('mockup-variant').get(),
    );

    final variantId = product.printifyVariantIdForColor('Black', size: 'L');
    final variantImages = product.imagesForVariantId(variantId);
    expect(variantId, 38192);
    expect(
      product.frontImageIndexForVariantId(
        variantId,
        sourceImages: variantImages,
      ),
      1,
    );
  });

  testWidgets(
      'a malformed product does not prevent a valid Firestore product from loading',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('products').doc('printify-tee').set({
      'active': true,
      'name': 'Printify Tee',
      'category': 'T-SHIRTS',
      'description': 'A heavyweight cotton tee.',
      'price': 2500,
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
      'images': [
        'https://images.example.com/default-front.jpg',
        'https://images.example.com/default-back.jpg',
      ],
      'printifyVariants': {'S': 101, 'M': 102},
      'printifyVariantPrices': {'S': 2500, 'M': 2800},
    });
    await firestore.collection('products').doc('recommended-tee').set({
      'active': true,
      'name': 'Recommended Tee',
      'category': 'T-SHIRTS',
      'description': 'Another heavyweight cotton tee.',
      'price': 3000,
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 2)),
      'images': [
        'https://images.example.com/recommended-front.jpg',
        'https://images.example.com/recommended-back.jpg',
      ],
    });
    await firestore.collection('products').doc('invalid-price').set({
      'active': true,
      'name': 'Invalid Product',
      'price': 'not-an-int',
      'currency': 'usd',
      'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeAuthStateProvider.overrideWith((ref) => Stream.value(null)),
          storeProductsFirestoreProvider.overrideWithValue(firestore),
          cartRepositoryProvider.overrideWithValue(
            CartRepository(
              firestore: firestore,
              preferences: preferences,
            ),
          ),
        ],
        child: const TwrxaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final productCard = find.byKey(const ValueKey('product-card-printify-tee'));
    await tester.ensureVisible(productCard);
    await tester.pumpAndSettle();
    await tester.tap(productCard);
    await tester.pumpAndSettle();
    for (var index = 1; index <= 6; index++) {
      await firestore.collection('products').doc('recommendation-$index').set({
        'active': true,
        'name': 'Recommendation $index',
        'category': 'T-SHIRTS',
        'description': 'Another product for the recommendation carousel.',
        'price': 3200,
        'currency': 'usd',
        'createdAt': Timestamp.fromDate(DateTime(2026, 8, 2 + index)),
        'images': [
          'https://images.example.com/recommendation-$index-front.jpg',
          'https://images.example.com/recommendation-$index-back.jpg',
        ],
      });
    }
    await tester.pumpAndSettle();

    expect(find.text('Printify Tee'), findsOneWidget);
    final bagRect = tester.getRect(find.byKey(const ValueKey('cart-button')));
    final closeRect =
        tester.getRect(find.byKey(const ValueKey('product-close')));
    expect(closeRect.left, greaterThanOrEqualTo(bagRect.right));
    final closeButton = find.byKey(const ValueKey('product-close'));
    final closeScale = find.ancestor(
      of: closeButton,
      matching: find.byType(AnimatedScale),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(closeButton));
    await mouse.moveTo(tester.getCenter(closeButton));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(closeScale).scale, 1.08);
    expect(find.byKey(const ValueKey('product-image-gallery')), findsOneWidget);
    expect(find.text('\$25.00'), findsOneWidget);
    expect(find.text('Recommended for purchase'), findsOneWidget);
    final recommendedCard =
        find.byKey(const ValueKey('recommended-product-recommended-tee'));
    expect(recommendedCard, findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('recommended-carousel-next')),
    );
    await tester.pumpAndSettle();
    final recommendedList = find.byKey(
      const ValueKey('recommended-products-list'),
    );
    expect(tester.widget<ListView>(recommendedList).clipBehavior, Clip.none);
    final recommendedScrollable = tester.state<ScrollableState>(
      find.descendant(
        of: recommendedList,
        matching: find.byType(Scrollable),
      ),
    );
    final startingOffset = recommendedScrollable.position.pixels;
    await tester.tap(
      find.byKey(const ValueKey('recommended-carousel-next')),
    );
    await tester.pumpAndSettle();
    expect(
      recommendedScrollable.position.pixels,
      closeTo(startingOffset + 202, 0.1),
    );
    await tester.tap(
      find.byKey(const ValueKey('recommended-carousel-previous')),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(recommendedCard);
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('recommended-image-recommended-tee-primary'),
      ),
      findsOneWidget,
    );
    final cardCenter = tester.getCenter(recommendedCard);
    await mouse.moveTo(cardCenter);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('recommended-image-recommended-tee-hover')),
      findsOneWidget,
    );
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('recommended-image-recommended-tee-primary'),
      ),
      findsOneWidget,
    );
    await tester
        .ensureVisible(find.byKey(const ValueKey('product-size-guide')));
    await tester.tap(find.byKey(const ValueKey('product-size-guide')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Size Grid'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Chest width'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('product-size-guide-image')),
      findsOneWidget,
    );
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('product-care-guide')));
    await tester.tap(find.byKey(const ValueKey('product-care-guide')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Taking Care of the Item'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('product-size-M')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-size-M')));
    await tester.pumpAndSettle();
    expect(find.text('\$28.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-add-to-cart')));
    await tester.pumpAndSettle();

    expect(find.text('Printify Tee added to your cart.'), findsOneWidget);
    final savedCart = jsonDecode(
      preferences.getString(guestCartStorageKey)!,
    ) as Map<String, dynamic>;
    final item = (savedCart['items'] as List).single as Map<String, dynamic>;
    expect(item['productId'], 'printify-tee');
    expect(item['variant'], 'M');
    expect(item['unitAmount'], 2800);
    expect(item['quantity'], 2);

    tester.view.physicalSize = const Size(600, 800);
    await tester.pumpAndSettle();
    await tester.ensureVisible(recommendedList);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('recommended-carousel-next')),
      findsNothing,
    );
    final mobileRecommendedScrollable = tester.state<ScrollableState>(
      find.descendant(
        of: recommendedList,
        matching: find.byType(Scrollable),
      ),
    );
    final mobileStartingOffset = mobileRecommendedScrollable.position.pixels;
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(recommendedList),
        scrollDelta: const Offset(0, 120),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      mobileRecommendedScrollable.position.pixels,
      closeTo(mobileStartingOffset + 202, 0.1),
    );
    final wheelScrolledOffset = mobileRecommendedScrollable.position.pixels;
    await tester.drag(recommendedList, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(
      mobileRecommendedScrollable.position.pixels,
      greaterThan(wheelScrolledOffset),
    );
  });

  testWidgets(
    'a color and size selection adds its exact Printify variant',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('products').doc('printify-color-tee').set({
        'active': true,
        'name': 'Color Tee',
        'category': 'T-SHIRTS',
        'description': 'A color and size product.',
        'price': 2500,
        'currency': 'usd',
        'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
        'images': [
          'https://images.example.com/mockup/tee/102/black-m-side.png?camera_label=side',
          'https://images.example.com/mockup/tee/102/black-m-front.png?camera_label=front',
          'https://images.example.com/mockup/tee/102/black-m-back.png?camera_label=back',
          'https://images.example.com/mockup/tee/103/white-s-side.png?camera_label=side',
          'https://images.example.com/mockup/tee/103/white-s-front.png?camera_label=front',
          'https://images.example.com/mockup/tee/103/white-s-back.png?camera_label=back',
          'https://images.example.com/mockup/tee/105/white-5xl-front.png?camera_label=front',
        ],
        'colors': [
          {
            'name': 'Black',
            'hex': '#123456',
            'images': [
              'https://images.example.com/mockup/tee/102/black-m-front.png?camera_label=front',
            ],
          },
          {
            'name': 'White',
            'hex': '#89ABCD',
            'images': <String>[],
          },
          {
            'name': 'Mystery Mauve',
            'hex': null,
            'images': <String>[],
          },
        ],
        'printifyVariants': {
          'Black / XS': 106,
          'Black / S': 101,
          'Black / M': 102,
          'White / S': 103,
          'White / M': 104,
          'White / 5XL': 105,
          'Mystery Mauve / M': 107,
        },
        'printifyVariantPrices': {
          'Black / XS': 2400,
          'Black / S': 2500,
          'Black / M': 2800,
          'White / S': 2500,
          'White / M': 2800,
          'White / 5XL': 3200,
          'Mystery Mauve / M': 2400,
        },
        'variantMatrix': [
          {
            'variantKey': 'Black / XS',
            'color': 'Black',
            'colorHex': '#123456',
            'size': 'XS',
            'printifyVariantId': 106,
            'unitAmount': 2400,
          },
          {
            'variantKey': 'Black / S',
            'color': 'Black',
            'colorHex': '#123456',
            'size': 'S',
            'printifyVariantId': 101,
            'unitAmount': 2500,
          },
          {
            'variantKey': 'Black / M',
            'color': 'Black',
            'colorHex': '#123456',
            'size': 'M',
            'printifyVariantId': 102,
            'unitAmount': 2800,
          },
          {
            'variantKey': 'White / S',
            'color': 'White',
            'colorHex': '#89ABCD',
            'size': 'S',
            'printifyVariantId': 103,
            'unitAmount': 2500,
          },
          {
            'variantKey': 'White / M',
            'color': 'White',
            'colorHex': '#89ABCD',
            'size': 'M',
            'printifyVariantId': 104,
            'unitAmount': 2800,
          },
          {
            'variantKey': 'White / 5XL',
            'color': 'White',
            'colorHex': '#89ABCD',
            'size': '5XL',
            'printifyVariantId': 105,
            'unitAmount': 3200,
          },
          {
            'variantKey': 'Mystery Mauve / M',
            'color': 'Mystery Mauve',
            'size': 'M',
            'printifyVariantId': 107,
            'unitAmount': 2400,
          },
        ],
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAuthStateProvider.overrideWith((ref) => Stream.value(null)),
            storeProductsFirestoreProvider.overrideWithValue(firestore),
            cartRepositoryProvider.overrideWithValue(
              CartRepository(
                firestore: firestore,
                preferences: preferences,
              ),
            ),
          ],
          child: const TwrxaApp(),
        ),
      );
      await tester.pumpAndSettle();

      final productCard =
          find.byKey(const ValueKey('product-card-printify-color-tee'));
      await tester.ensureVisible(productCard);
      await tester.pumpAndSettle();
      await tester.tap(productCard);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('product-color-label')), findsOneWidget);

      expect(find.text('Color: Black'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/102/black-m-front.png?camera_label=front',
        )),
        findsOneWidget,
      );
      expect(find.byType(AnimatedSwitcher), findsWidgets);
      expect(
        find.byKey(const ValueKey('product-gallery-previous')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('product-gallery-next')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/102/black-m-back.png?camera_label=back',
        )),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('product-color-Black')), findsOneWidget);
      final blackSwatchImage = tester.widget<Image>(
        find.byKey(const ValueKey('product-color-image-Black')),
      );
      expect(
        (blackSwatchImage.image as NetworkImage).url,
        'https://images.example.com/mockup/tee/102/black-m-front.png?camera_label=front',
      );
      expect(find.text('Mystery Mauve'), findsOneWidget);
      final unmappedSwatch = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('product-color-fallback-Mystery Mauve')),
      );
      expect(unmappedSwatch.color, const Color(0xFF727A75));
      expect(find.byKey(const ValueKey('product-size-XS')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-size-M')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('product-size-XS')));
      await tester.pumpAndSettle();
      expect(find.text('Size: XS'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/102/black-m-front.png?camera_label=front',
        )),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('product-size-M')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('product-color-White')));
      await tester.pumpAndSettle();
      expect(find.text('Color: White'), findsOneWidget);
      expect(find.text('Size: M'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/103/white-s-front.png?camera_label=front',
        )),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('product-gallery-next')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/103/white-s-back.png?camera_label=back',
        )),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('product-gallery-previous')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/103/white-s-front.png?camera_label=front',
        )),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('product-size-5XL')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('product-size-5XL')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/105/white-5xl-front.png?camera_label=front',
        )),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('product-size-S')));
      await tester.pumpAndSettle();
      expect(find.text('\$25.00'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(
          'product-image-https://images.example.com/mockup/tee/103/white-s-front.png?camera_label=front',
        )),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('product-add-to-cart')));
      await tester.pumpAndSettle();
      final savedCart = jsonDecode(
        preferences.getString(guestCartStorageKey)!,
      ) as Map<String, dynamic>;
      final item = (savedCart['items'] as List).single as Map<String, dynamic>;
      expect(item['variant'], 'White / S');
      expect(item['variantId'], 103);
      expect(item['unitAmount'], 2500);

      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('product-quantity-controls')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('product-gallery-next')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
