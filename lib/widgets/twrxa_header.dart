import 'package:flutter/material.dart';

const _acid = Color(0xFF39FF14);
const _black = Color(0xFF080B09);
const _line = Color(0xFF28312B);

class TwrxaHeader extends StatelessWidget {
  const TwrxaHeader({
    required this.bagLabel,
    required this.onBag,
    required this.onNewDrop,
    required this.onApparel,
    required this.onAccessories,
    super.key,
    this.onMenu,
    this.onSearch,
    this.onClose,
  });

  final String bagLabel;
  final VoidCallback onBag;
  final VoidCallback onNewDrop;
  final VoidCallback onApparel;
  final VoidCallback onAccessories;
  final VoidCallback? onMenu;
  final VoidCallback? onSearch;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width > 840;
        final compact = width < 430;
        final horizontal = width < 600 ? 20.0 : 44.0;
        return Container(
          width: double.infinity,
          color: _black,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 34,
                width: double.infinity,
                color: _acid,
                alignment: Alignment.center,
                child: const Text(
                  'TWRXA SUPPLY — THE NEW DROP IS LIVE',
                  style: TextStyle(
                    color: _black,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.7,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 16),
                child: Row(
                  children: [
                    if (!wide && onClose == null)
                      Builder(
                        builder: (context) => IconButton(
                          key: const ValueKey('store-drawer-button'),
                          tooltip: 'Open store menu',
                          onPressed:
                              onMenu ?? () => Scaffold.of(context).openDrawer(),
                          icon: const Icon(Icons.menu_rounded),
                        ),
                      ),
                    if (!wide && onClose == null) const SizedBox(width: 4),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TWRXA',
                          key: ValueKey('brand-wordmark'),
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            height: 0.95,
                            letterSpacing: 2.4,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'SUPPLY CO.',
                          style: TextStyle(
                            color: _acid.withValues(alpha: 0.9),
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.5,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    if (wide) ...[
                      _NavLink(label: 'NEW DROP', onTap: onNewDrop),
                      const SizedBox(width: 24),
                      _NavLink(label: 'APPAREL', onTap: onApparel),
                      const SizedBox(width: 24),
                      _NavLink(label: 'ACCESSORIES', onTap: onAccessories),
                      const SizedBox(width: 28),
                    ],
                    if (!compact && onSearch != null) ...[
                      IconButton(
                        tooltip: 'Search products',
                        onPressed: onSearch,
                        icon: const Icon(Icons.search_rounded),
                      ),
                      const SizedBox(width: 4),
                    ],
                    OutlinedButton.icon(
                      key: const ValueKey('cart-button'),
                      onPressed: onBag,
                      icon: const Icon(
                        Icons.shopping_bag_outlined,
                        size: 17,
                      ),
                      label: Text(bagLabel),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: _line),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        minimumSize: const Size(100, 42),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    if (onClose != null) ...[
                      const SizedBox(width: 8),
                      _AnimatedCloseButton(onPressed: onClose!),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedCloseButton extends StatefulWidget {
  const _AnimatedCloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_AnimatedCloseButton> createState() => _AnimatedCloseButtonState();
}

class _AnimatedCloseButtonState extends State<_AnimatedCloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedScale(
        scale: _hovered ? 1.08 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedRotation(
          turns: _hovered ? 0.06 : 0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: IconButton(
            key: const ValueKey('product-close'),
            tooltip: 'Close product',
            onPressed: widget.onPressed,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  color: _hovered ? _acid : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 2,
                width: _hovered ? 24 : 0,
                decoration: const BoxDecoration(
                  color: _acid,
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
