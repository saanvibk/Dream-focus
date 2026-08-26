class ShopItem {
  final String id, name, category, description, icon;
  final int price;
  final bool repeatable;
  const ShopItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.icon,
    this.repeatable = false,
  });
}

List<ShopItem> shopCatalog = <ShopItem>[
  ShopItem(
    id: 'bungalow',
    name: 'Bungalow',
    category: 'Home',
    price: 500,
    description: 'A welcoming home for everyday dreams.',
    icon: '🏠',
  ),
  ShopItem(
    id: 'cozy_cabin',
    name: 'Cozy Cabin',
    category: 'Home',
    price: 3500,
    description: 'A peaceful pixel-art cabin for your dream world.',
    icon: '🏡',
  ),
  ShopItem(
    id: 'fountain', name: 'Fountain', category: 'Home', price: 2500,
    description: 'A calming centerpiece.', icon: '⛲',
  ),
  ShopItem(
    id: 'gazebo', name: 'Gazebo', category: 'Home', price: 3500,
    description: 'A quiet place to pause.', icon: '🏡',
  ),
  ShopItem(
    id: 'greenhouse', name: 'Greenhouse', category: 'Home', price: 4000,
    description: 'Grow something beautiful.', icon: '🌱',
  ),
  ShopItem(
    id: 'windmill', name: 'Windmill', category: 'Home', price: 4500,
    description: 'A landmark for your world.', icon: '🌬️',
  ),
  ShopItem(
    id: 'bicycle', name: 'Bicycle', category: 'Vehicles',
    price: 300,
    description: 'A fresh-air ride.',
    icon: '🚲',
  ),
  ShopItem(
    id: 'bike', name: 'Bike', category: 'Vehicles', price: 1000,
    description: 'Move through the day with ease.', icon: '🏍️',
  ),
  ShopItem(
    id: 'car', name: 'Car', category: 'Vehicles', price: 5000,
    description: 'A dependable journey.', icon: '🚗',
  ),
  ShopItem(
    id: 'supercar', name: 'Supercar', category: 'Vehicles', price: 15000,
    description: 'Drive toward the extraordinary.', icon: '🏎️',
  ),
  ShopItem(
    id: 'dog',
    name: 'Dog',
    category: 'Pets',
    price: 1500,
    description: 'A loyal companion.',
    icon: '🐶',
  ),
  ShopItem(
    id: 'cat',
    name: 'Cat',
    category: 'Pets',
    price: 1500,
    description: 'A curious companion.',
    icon: '🐱',
  ),
  ShopItem(
    id: 'golden_retriever',
    name: 'Golden Retriever',
    category: 'Pets',
    price: 3000,
    description: 'An extra dose of sunshine.',
    icon: '🐕',
  ),
  ShopItem(id: 'campsite', name: 'Campsite', category: 'Nature', price: 1200, description: 'A place to reconnect outdoors.', icon: '⛺'),
  ShopItem(id: 'fence', name: 'Fence', category: 'Nature', price: 400, description: 'A simple boundary for your world.', icon: '🪵'),
  ShopItem(id: 'fishing_dock', name: 'Fishing Dock', category: 'Nature', price: 1800, description: 'A peaceful spot by the water.', icon: '🎣'),
  ShopItem(id: 'flower_path', name: 'Flower Path', category: 'Nature', price: 900, description: 'A colorful path through nature.', icon: '🌼'),
  ShopItem(id: 'logs', name: 'Logs', category: 'Nature', price: 500, description: 'A rustic touch for the outdoors.', icon: '🪵'),
  ShopItem(id: 'pond', name: 'Pond', category: 'Nature', price: 1600, description: 'A quiet pool for your world.', icon: '🫧'),
  ShopItem(id: 'rocks', name: 'Rocks', category: 'Nature', price: 350, description: 'Natural texture for your landscape.', icon: '🪨'),
  ShopItem(id: 'stump', name: 'Stump', category: 'Nature', price: 300, description: 'A small woodland detail.', icon: '🪵'),
  ShopItem(id: 'trunk', name: 'Trunk', category: 'Nature', price: 600, description: 'A sturdy natural accent.', icon: '🌳'),
];
