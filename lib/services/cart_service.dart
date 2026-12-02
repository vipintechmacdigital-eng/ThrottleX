import 'dart:convert';
import 'package:http/http.dart' as http;
class CartService {
  static const String shopDomain =
      'vipin-gehlot-development.myshopify.com';

  static const String storefrontAccessToken =
      '9c8d3552eb65e0ca018b0b12bd84e9c5';

  static const String apiVersion = '2026-07';
  String? cartId;

  Future<String> createCart({
    required String variantId,
    int quantity = 1,
  }) async {
    const query = r'''
      mutation cartCreate($input: CartInput!) {
        cartCreate(input: $input) {
          cart {
            id
          }
    
          userErrors {
            field
            message
          }
        }
      }
    ''';
    final variables = {
      'input': {
        'lines': [
          {
            'merchandiseId': variantId,
            'quantity': quantity,
          },
        ],
      },
    };
    final response = await http.post(
      Uri.parse(
        'https://$shopDomain/api/$apiVersion/graphql.json',
      ),
      headers: {
        'Content-Type': 'application/json',
        'X-Shopify-Storefront-Access-Token':
        storefrontAccessToken,
      },
      body: jsonEncode({
        'query': query,
        'variables': variables,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(
        'Shopify API Error: ${response.statusCode}',
      );
    }
    final cartData = data['data']?['cartCreate'];

    if (cartData == null) {
      throw Exception('Cart creation failed');
    }
    final errors = cartData['userErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors[0]['message']);
    }
    final cart = cartData['cart'];

    if (cart == null) {
      throw Exception('Cart was not created');
    }

    cartId = cart['id'];

    return cartId!;
  }
Future<Map<String, dynamic>> getCart(String id) async {
  cartId = id;
  const query = r'''
  query getCart($id: ID!) {
    cart(id: $id) {
      id
      totalQuantity
      checkoutUrl
       cost {
        subtotalAmount {
          amount
          currencyCode
        }
        totalAmount {
          amount
          currencyCode
        }
      }
      lines(first: 20) {
        nodes {
          id
          quantity

          merchandise {
            ... on ProductVariant {
              id
              title

              product {
                title
                featuredImage {
                  url
                }
              }

              price {
                amount
                currencyCode
              }
            }
          }
        }
      }
    }
  }
''';
  final variables = {
    'id': id,
  };
  final response = await http.post(
    Uri.parse(
      'https://$shopDomain/api/$apiVersion/graphql.json',
    ),
    headers: {
      'Content-Type': 'application/json',
      'X-Shopify-Storefront-Access-Token':
      storefrontAccessToken,
    },
    body: jsonEncode({
      'query': query,
      'variables': variables,
    }),
  );
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    throw Exception(
      'Shopify API Error: ${response.statusCode}',
    );
  }
  final cart = data['data']?['cart'];

  if (cart == null) {
    throw Exception('Cart not found');
  }
  return Map<String, dynamic>.from(cart);
}
Future<Map<String, dynamic>> updateCartQuantity({
required String lineId,
required int quantity,
}) async {
  const query = r'''
  mutation cartLinesUpdate(
    $cartId: ID!,
    $lines: [CartLineUpdateInput!]!
  ) {
    cartLinesUpdate(
      cartId: $cartId,
      lines: $lines
    ) {
      cart {
        id
        totalQuantity
        checkoutUrl
      
        cost {
          subtotalAmount {
            amount
            currencyCode
          }
      
          totalAmount {
            amount
            currencyCode
          }
        }
      
        lines(first: 20) {
          nodes {
            id
            quantity
      
            merchandise {
              ... on ProductVariant {
                id
                title
      
                product {
                  title
                  featuredImage {
                    url
                  }
                }
      
                price {
                  amount
                  currencyCode
                }
              }
            }
          }
        }
      }

      userErrors {
        field
        message
      }
    }
  }
''';
  final variables = {
    'cartId': cartId,
    'lines': [
      {
        'id': lineId,
        'quantity': quantity,
      },
    ],
  };
  final response = await http.post(
    Uri.parse(
      'https://$shopDomain/api/$apiVersion/graphql.json',
    ),
    headers: {
      'Content-Type': 'application/json',
      'X-Shopify-Storefront-Access-Token':
      storefrontAccessToken,
    },
    body: jsonEncode({
      'query': query,
      'variables': variables,
    }),
  );
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    throw Exception(
      'Shopify API Error: ${response.statusCode}',
    );
  }
  final cartData = data['data']?['cartLinesUpdate'];

  if (cartData == null) {
    throw Exception('Cart update failed');
  }
  final errors = cartData['userErrors'] ?? [];

  if (errors.isNotEmpty) {
    throw Exception(errors[0]['message']);
  }
  final cart = cartData['cart'];

  if (cart == null) {
    throw Exception('Updated cart not found');
  }

  return Map<String, dynamic>.from(cart);
}
Future<Map<String, dynamic>> removeCartItem({
required String lineId,
}) async {
  const query = r'''
    mutation cartLinesRemove(
      $cartId: ID!,
      $lineIds: [ID!]!
    ) {
      cartLinesRemove(
        cartId: $cartId,
        lineIds: $lineIds
      ) {
        cart {
  id
  totalQuantity
  checkoutUrl

  cost {
    subtotalAmount {
      amount
      currencyCode
    }

    totalAmount {
      amount
      currencyCode
    }
  }

  lines(first: 20) {
    nodes {
      id
      quantity

      merchandise {
        ... on ProductVariant {
          id
          title

          product {
            title
            featuredImage {
              url
            }
          }

          price {
            amount
            currencyCode
          }
        }
      }
    }
  }
}

        userErrors {
          field
          message
        }
      }
    }
  ''';
  final variables = {
    'cartId': cartId,
    'lineIds': [
      lineId,
    ],
  };
  final response = await http.post(
    Uri.parse(
      'https://$shopDomain/api/$apiVersion/graphql.json',
    ),
    headers: {
      'Content-Type': 'application/json',
      'X-Shopify-Storefront-Access-Token':
      storefrontAccessToken,
    },
    body: jsonEncode({
      'query': query,
      'variables': variables,
    }),
  );
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    throw Exception(
      'Shopify API Error: ${response.statusCode}',
    );
  }
  final cartData = data['data']?['cartLinesRemove'];

  if (cartData == null) {
    throw Exception('Cart item removal failed');
  }
  final errors = cartData['userErrors'] ?? [];

  if (errors.isNotEmpty) {
    throw Exception(errors[0]['message']);
  }
  final cart = cartData['cart'];

  if (cart == null) {
    throw Exception('Updated cart not found');
  }

  return Map<String, dynamic>.from(cart);
}
}