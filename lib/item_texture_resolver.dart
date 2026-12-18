import 'item_texture_catalog.dart';

/// Only use recognized vanilla IDs. Custom namespaces must never silently
/// display a different vanilla item with the same suffix.
enum ItemTextureKind { item, block }

class ItemTexture {
  final String name;
  final ItemTextureKind kind;
  const ItemTexture(this.name, this.kind);
  String get asset => 'assets/item_textures/${kind.name}/$name.png';
}

const _bedrockAliases = <String, String>{
  'wooden_door': 'oak_door',
  'wooden_trapdoor': 'oak_trapdoor',
  'wooden_button': 'oak_button',
  'wooden_pressure_plate': 'oak_pressure_plate',
  'fence_gate': 'oak_fence_gate',
  'brick_block': 'bricks',
  'stonebrick': 'stone_bricks',
  'netherbrick': 'nether_brick',
  'nether_brick_block': 'nether_bricks',
  'grass_path': 'dirt_path',
  'melon_block': 'melon',
  'web': 'cobweb',
  'lit_pumpkin': 'jack_o_lantern',
  'totem': 'totem_of_undying',
  'fireball': 'fire_charge',
  'reeds': 'sugar_cane',
  'speckled_melon': 'glistering_melon_slice',
  'magma': 'magma_block',
  'slime': 'slime_block',
};
const _woodFamilies = <String>{
  'oak','spruce','birch','jungle','acacia','dark_oak','mangrove','cherry',
  'pale_oak','bamboo','crimson','warped',
};
const _masonry = <String,String>{
  'brick':'bricks','stone_brick':'stone_bricks','mossy_stone_brick':'mossy_stone_bricks',
  'nether_brick':'nether_bricks','red_nether_brick':'red_nether_bricks',
  'deepslate_brick':'deepslate_bricks','deepslate_tile':'deepslate_tiles',
  'tuff_brick':'tuff_bricks','mud_brick':'mud_bricks','prismarine_brick':'prismarine_bricks',
  'end_stone_brick':'end_stone_bricks','resin_brick':'resin_bricks',
  'blackstone':'blackstone','polished_blackstone_brick':'polished_blackstone_bricks',
  'quartz':'quartz_block_side','smooth_quartz':'quartz_block_bottom',
  'purpur':'purpur_block','copper':'copper_block','cut_copper':'cut_copper',
  'stone':'stone','smooth_stone':'smooth_stone','cobblestone':'cobblestone',
  'mossy_cobblestone':'mossy_cobblestone','cobbled_deepslate':'cobbled_deepslate',
  'polished_deepslate':'polished_deepslate','tuff':'tuff','polished_tuff':'polished_tuff',
  'polished_blackstone':'polished_blackstone','andesite':'andesite','polished_andesite':'polished_andesite',
  'diorite':'diorite','polished_diorite':'polished_diorite','granite':'granite',
  'polished_granite':'polished_granite','sandstone':'sandstone','red_sandstone':'red_sandstone',
  'smooth_sandstone':'sandstone_top','smooth_red_sandstone':'red_sandstone_top',
  'prismarine':'prismarine','dark_prismarine':'dark_prismarine','bamboo_mosaic':'bamboo_mosaic',
};
const _blockFaces = <String,String>{
  'grass_block':'grass_block_side',
  'podzol':'podzol_side','mycelium':'mycelium_side',
  'crafting_table':'crafting_table_front','furnace':'furnace_front',
  'blast_furnace':'blast_furnace_front','smoker':'smoker_front',
  'barrel':'barrel_side','bookshelf':'bookshelf','chiseled_bookshelf':'chiseled_bookshelf_occupied',
  'tnt':'tnt_side','pumpkin':'pumpkin_side','carved_pumpkin':'carved_pumpkin',
  'jack_o_lantern':'jack_o_lantern','melon':'melon_side','hay_block':'hay_block_side',
  'dried_kelp_block':'dried_kelp_side','quartz_block':'quartz_block_side',
  'sandstone':'sandstone','red_sandstone':'red_sandstone',
  'cake':'cake_side','cactus':'cactus_side','farmland':'farmland',
};

ItemTexture? resolveItemTexture(String rawId) {
  final id = rawId.trim().toLowerCase();
  // Snapshots normally carry complete identifiers, e.g. minecraft:iron_ingot.
  // Unnamespaced legacy values are accepted; unknown addon names stay unknown.
  final parts = id.split(':');
  if (parts.length > 2 || (parts.length == 2 && parts.first != 'minecraft')) return null;
  final raw = parts.last;
  if (!RegExp(r'^[a-z0-9_]+$').hasMatch(raw)) return null;
  final name = _bedrockAliases[raw] ?? raw;
  ItemTexture? direct(String n) {
    if (faithfulItemNames.contains(n)) return ItemTexture(n, ItemTextureKind.item);
    if (faithfulBlockNames.contains(n)) return ItemTexture(n, ItemTextureKind.block);
    return null;
  }
  final match = direct(name);
  if (match != null) return match;
  final face = _blockFaces[name];
  if (face != null && faithfulBlockNames.contains(face)) return ItemTexture(face, ItemTextureKind.block);
  for (final suffix in ['_fence_gate','_pressure_plate','_stairs','_slab','_fence','_button','_wall']) {
    if (!name.endsWith(suffix)) continue;
    final family = name.substring(0, name.length-suffix.length);
    final texture = _woodFamilies.contains(family) ? '${family}_planks' : _masonry[family];
    if (texture != null && faithfulBlockNames.contains(texture)) return ItemTexture(texture, ItemTextureKind.block);
  }
  if (name.endsWith('_wood')) {
    final log = '${name.substring(0,name.length-5)}_log';
    if (faithfulBlockNames.contains(log)) return ItemTexture(log, ItemTextureKind.block);
  }
  if (name.endsWith('_hyphae')) {
    final stem = '${name.substring(0,name.length-7)}_stem';
    if (faithfulBlockNames.contains(stem)) return ItemTexture(stem, ItemTextureKind.block);
  }
  return null;
}

