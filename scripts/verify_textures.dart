import 'dart:io';
import 'package:damarccrr/item_texture_catalog.dart';
import 'package:damarccrr/item_texture_resolver.dart';

void check(bool condition, String reason) {
  if (!condition) throw StateError(reason);
}

void main() {
  for (final n in faithfulItemNames) {
    check(File('assets/item_textures/item/$n.png').existsSync(), 'Missing item asset: $n');
  }
  for (final n in faithfulBlockNames) {
    check(File('assets/item_textures/block/$n.png').existsSync(), 'Missing block asset: $n');
  }
  for (final n in ['diamond_sword','iron_ingot','apple','diamond_helmet','diamond_pickaxe','enchanted_book','splash_potion','bundle']) {
    check(resolveItemTexture('minecraft:$n')?.kind==ItemTextureKind.item, 'Expected item: $n');
  }
  for (final n in ['stone','oak_log','spruce_log','spruce_trapdoor','deepslate_tile_stairs','brick_stairs','oak_stairs','oak_planks','stripped_oak_log','spruce_fence','dark_oak_slab']) {
    check(resolveItemTexture('minecraft:$n')!=null, 'Expected block: $n');
  }
  check(resolveItemTexture('addon:diamond_sword')==null,'Custom namespace must not be mapped to vanilla');
  check(resolveItemTexture('minecraft:../../secret')==null,'Invalid ID must be rejected');
  check(resolveItemTexture('minecraft:id_does_not_exist_2468')==null,'Unknown ID must return no image');
  stdout.writeln('Verified ${faithfulItemNames.length} item images and ${faithfulBlockNames.length} block images.');
}
