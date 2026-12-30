import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class ShopifyService {
  static const String shopDomain =
      'vipin-gehlot-development.myshopify.com';

  static const String storefrontAccessToken =
      '9c8d3552eb65e0ca018b0b12bd84e9c5';

  static const String apiVersion = '2026-07';
Future<List<dynamic>> getProducts() async {
  const query = r'''
    query {
      products(first: 10) {
        nodes {
          id
          title
          description
          featuredImage {
            url
            altText
          }
          images(first: 10) {
            nodes {
              url
              altText
            }
          }
          priceRange {
            minVariantPrice {
              amount
              currencyCode
            }
          }
          
          options {
            name
            optionValues {
              name
            }
          }

          variants(first: 50) {
            nodes {
              id
              title
              availableForSale
              selectedOptions {
                name
                value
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
  ''';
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
    }),
  );
  final data = jsonDecode(response.body);
  if (response.statusCode != 200) {
    throw Exception(
      'Shopify API Error: ${response.statusCode}',
    );
  }
  final products = data['data']?['products']?['nodes'] ?? [];

  return products;
}

  Future<List<dynamic>> getCollections() async {
    const query = r'''
    query {
      collections(first: 10) {
        nodes {
          id
          title
          handle
          image {
            url
            altText
          }
        }
      }
    }  
  ''';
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
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(
        'Shopify API Error: ${response.statusCode}',
      );

    }
    final collections =
        data['data']?['collections']?['nodes'] ?? [];

    return collections;
  }

  Future<List<dynamic>> getCollectionProducts(
      String collectionId,
      ) async {
    const query = r'''
    query getCollectionProducts($id: ID!) {
      collection(id: $id) {
        products(first: 20) {
          nodes {
            id
            title
            description
            featuredImage {
              url
              altText
            }
            images(first: 10) {
              nodes {
                url
                altText
              }
            }
            priceRange {
              minVariantPrice {
                amount
                currencyCode
              }
            }
            options {
              name
              optionValues {
                name
              }
            }
            variants(first: 50) {
              nodes {
                id
                title
                availableForSale
                selectedOptions {
                  name
                  value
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
        'variables': {
          'id': collectionId,
        },
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(
        'Shopify API Error: ${response.statusCode}',
      );
    }

    final products =
        data['data']?['collection']?['products']?['nodes'] ?? [];

    return products;


  }

  Future<List<dynamic>> getCustomerOrders({
    required String customerAccessToken,
  }) async {

    const query = r'''
  query getCustomerOrders($customerAccessToken: String!) {
    customer(customerAccessToken: $customerAccessToken) {
      orders(first: 20, reverse: true) {
        nodes {
          id
          name
          orderNumber
          processedAt
          financialStatus
          fulfillmentStatus

          totalPrice {
            amount
            currencyCode
          }

          subtotalPrice {
            amount
            currencyCode
          }

          totalShippingPrice {
            amount
            currencyCode
          }

          totalTax {
            amount
            currencyCode
          }

          totalRefunded {
            amount
            currencyCode
          }

          lineItems(first: 10) {
            nodes {
              title
              quantity

              discountedTotalPrice {
                amount
                currencyCode
              }

              originalTotalPrice {
                amount
                currencyCode
              }
            }
          }

          shippingAddress {
            firstName
            lastName
            address1
            address2
            city
            province
            zip
            country
            phone
          }

          statusUrl

          successfulFulfillments {
            trackingCompany

            trackingInfo {
              number
              url
            }
          }
        }
      }
    }
  }
  ''';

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
        'variables': {
          'customerAccessToken': customerAccessToken,
        },
      }),
    );

    debugPrint('Orders API Status: ${response.statusCode}');

    if (response.statusCode != 200) {
      throw Exception(
        'Shopify API Error: ${response.statusCode}',
      );
    }

    final data = jsonDecode(response.body);

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      for (final error in graphQLErrors) {
        debugPrint('GraphQL Error: ${error['message']}');
      }

      throw Exception(graphQLErrors.first['message']);
    }

    final customer = data['data']?['customer'];

    if (customer == null) {
      debugPrint('Customer is NULL');

      throw Exception(
        'Customer not found. Please login again.',
      );
    }

    final orders = customer['orders']?['nodes'] ?? [];

    debugPrint('Total Orders Found: ${orders.length}');

    return List<dynamic>.from(orders);
  }


}