import 'package:flutter/material.dart';
import 'item_texture_resolver.dart';
export 'item_texture_resolver.dart';

IconData itemFallbackIcon(String id) {
  final n=id.split(':').last;
  if(n.contains('sword')||n.contains('axe')||n.contains('shovel')||n.contains('hoe'))return Icons.build_outlined;
  if(n.contains('helmet')||n.contains('chestplate')||n.contains('leggings')||n.contains('boots')||n.contains('shield'))return Icons.shield_outlined;
  if(n.contains('potion')||n.contains('bottle'))return Icons.science_outlined;
  if(n.contains('apple')||n.contains('bread')||n.contains('carrot')||n.contains('potato')||n.contains('beef')||n.contains('fish'))return Icons.restaurant_outlined;
  if(n.contains('diamond')||n.contains('emerald')||n.contains('quartz')||n.contains('ore'))return Icons.diamond_outlined;
  if(n.contains('book'))return Icons.menu_book_outlined;
  return Icons.view_in_ar_outlined;
}

/// Bounded image dimensions, local bundled PNGs, no network or dynamic paths
/// from Firebase. No color tint: the selected slot has a colored border only.
class ItemTextureImage extends StatelessWidget {
  final String itemId;
  final double size;
  final Color? fallbackColor;
  const ItemTextureImage({super.key, required this.itemId, this.size=36, this.fallbackColor});

  @override
  Widget build(BuildContext context) {
    final texture=resolveItemTexture(itemId);
    Widget fallback() => Tooltip(
      message:'لا توجد صورة مطابقة لهذا العنصر',
      child:Icon(itemFallbackIcon(itemId),size:size*0.65,color:fallbackColor??Theme.of(context).colorScheme.onSurfaceVariant),
    );
    return SizedBox.square(
      dimension:size,
      child:texture==null?fallback():Image.asset(
        texture.asset, fit:BoxFit.contain, filterQuality:FilterQuality.none,
        excludeFromSemantics:true,
        errorBuilder:(context,error,stackTrace)=>fallback(),
      ),
    );
  }
}
