
class ApiConfig {
  static const String shopDomain =
      'vipin-gehlot-development.myshopify.com';

  static const String clientId =
      'f4c727b7-04f0-41f4-a122-1642fa3b8dd5';

  static const String redirectUri =
      'shop.95459311917.app://callback';

  // Shopify OpenID discovery
  static const String discoveryUrl =
      'https://$shopDomain/.well-known/openid-configuration';

  // Customer Account API discovery
  static const String customerApiDiscoveryUrl =
      'https://$shopDomain/.well-known/customer-account-api';

  static const String scope =
      'openid email customer-account-api:full';
}