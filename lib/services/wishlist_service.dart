import 'package:shared_preferences/shared_preferences.dart';
class WishlistService {
  Future<void> addToWishlist(String productId) async {
    final prefs = await SharedPreferences.getInstance();

    List<String> wishlist = prefs.getStringList('wishlist') ?? [];

    if (!wishlist.contains(productId)) {
      wishlist.add(productId);
      await prefs.setStringList('wishlist', wishlist);
    }
  }
  Future<void> removeFromWishlist(String productId) async {
    final prefs = await SharedPreferences.getInstance();

    List<String> wishlist = prefs.getStringList('wishlist') ?? [];

    wishlist.remove(productId);

    await prefs.setStringList('wishlist', wishlist);
  }
  Future<List<String>> getWishlist() async {
    final prefs = await SharedPreferences.getInstance();

    return prefs.getStringList('wishlist') ?? [];
  }
  Future<bool> isInWishlist(String productId) async {
    List<String> wishlist = await getWishlist();

    return wishlist.contains(productId);
  }
}