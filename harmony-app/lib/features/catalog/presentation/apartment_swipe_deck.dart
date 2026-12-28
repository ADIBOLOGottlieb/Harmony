import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/design_tokens.dart';
import '../domain/apartment.dart';
import 'property_card.dart';

/// Carrousel de biens parcourable au geste ou avec les commandes précédent/suivant.
class ApartmentSwipeDeck extends StatefulWidget {
  const ApartmentSwipeDeck({super.key, required this.apartments, required this.onTap});

  final List<Apartment> apartments;
  final ValueChanged<Apartment> onTap;

  @override
  State<ApartmentSwipeDeck> createState() => _ApartmentSwipeDeckState();
}

class _ApartmentSwipeDeckState extends State<ApartmentSwipeDeck> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: .88);
  }

  @override
  void didUpdateWidget(covariant ApartmentSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.apartments.length != widget.apartments.length) {
      _index = widget.apartments.isEmpty ? 0 : _index.clamp(0, widget.apartments.length - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(_index);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (page < 0 || page >= widget.apartments.length) return;
    if (reduceMotion(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(page, duration: HMotion.base, curve: HMotion.standard);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.apartments.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: const ValueKey('apartment-swipe-deck'),
            controller: _controller,
            itemCount: widget.apartments.length,
            onPageChanged: (page) {
              HapticFeedback.selectionClick();
              setState(() => _index = page);
            },
            itemBuilder: (context, index) {
              final apartment = widget.apartments[index];
              return AnimatedBuilder(
                animation: _controller,
                child: PropertyCard(apartment: apartment, onTap: () => widget.onTap(apartment)),
                builder: (context, child) {
                  final page = _controller.hasClients ? _controller.page ?? _index.toDouble() : _index.toDouble();
                  final distance = (page - index).abs().clamp(0.0, 1.0);
                  return Transform.translate(
                    offset: Offset(0, distance * 6),
                    child: Transform.scale(scale: 1 - distance * .035, child: child),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.gutter),
          child: Row(
            children: [
              IconButton(
                tooltip: t('Appartement précédent'),
                onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  label: t('Appartement {current} sur {total}', {
                    'current': '${_index + 1}',
                    'total': '${widget.apartments.length}',
                  }),
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_index + 1} / ${widget.apartments.length}',
                          style: HText.labelSmall.copyWith(color: context.cs.onSurface),
                        ),
                        const SizedBox(height: HSpace.xxs),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(HRadius.pill),
                          child: LinearProgressIndicator(
                            value: (_index + 1) / widget.apartments.length,
                            minHeight: 3,
                            backgroundColor: context.hc.hairline,
                            color: context.hc.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: t('Appartement suivant'),
                onPressed: _index < widget.apartments.length - 1 ? () => _goTo(_index + 1) : null,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
