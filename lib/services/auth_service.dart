import 'dart:convert';
import 'package:http/http.dart' as http;

class AuthService {
  // Shopify Store
  static const String shopDomain = 'vipin-gehlot-development.myshopify.com';

  // Shopify Storefront Access Token
  static const String storefrontAccessToken =
      '9c8d3552eb65e0ca018b0b12bd84e9c5';

  static const String apiVersion = '2026-07';

  Future<Map<String, dynamic>> signup({
    required String name,
    required String email,
    required String mobile,
    required String password,
  }) async {
    final nameParts = name.trim().split(RegExp(r'\s+'));

    final firstName = nameParts.first;

    final lastName = nameParts.length > 1
        ? nameParts.sublist(1).join(' ')
        : '';

    const query = r'''
      mutation customerCreate($input: CustomerCreateInput!) {
        customerCreate(input: $input) {
          customer {
            id
            firstName
            lastName
            email
            phone
          }

          customerUserErrors {
            field
            message
            code
          }
        }
      }
    ''';

    final variables = {
      'input': {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': mobile,
        'password': password,
        'acceptsMarketing': false,
      }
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

    final payload = data['data']?['customerCreate'];

    if (payload == null) {
      throw Exception('Customer creation failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors[0]['message']);
    }

    final customer = payload['customer'];

    if (customer == null) {
      throw Exception('Customer was not created');
    }

    return Map<String, dynamic>.from(customer);
  }
  Future<Map<String, dynamic>> login({
  required String email,
  required String password,
  }) async {
    const query = r'''
  mutation customerAccessTokenCreate($input: CustomerAccessTokenCreateInput!) {
    customerAccessTokenCreate(input: $input) {
      customerAccessToken {
        accessToken
        expiresAt
      }

      customerUserErrors {
        field
        message
        code
      }
    }
  }
''';
    final variables = {
      'input': {
        'email': email,
        'password': password,
      }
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
    final payload = data['data']?['customerAccessTokenCreate'];

    if (payload == null) {
      throw Exception('Login failed');
    }
    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors[0]['message']);
    }
    final customerAccessToken =
    payload['customerAccessToken'];

    if (customerAccessToken == null) {
      throw Exception('Login failed: Access token not received');
    }
    return Map<String, dynamic>.from(customerAccessToken);
  }
  Future<Map<String, dynamic>> getCustomer({
    required String customerAccessToken,
  }) async {
    const query = r'''
    query getCustomer($customerAccessToken: String!) {
      customer(customerAccessToken: $customerAccessToken) {
        id
        firstName
        lastName
        displayName
        email
        phone
        avatarUrl
      
        defaultAddress {
          id
        }
      
        addresses(first: 20) {
          nodes {
            id
            firstName
            lastName
            address1
            address2
            city
            province
            provinceCode
            country
            countryCodeV2
            zip
            phone
            company
            name
            formatted
          }
        }
      }
    }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final customer = data['data']?['customer'];

    if (customer == null) {
      throw Exception(
        'Customer not found. Please login again.',
      );
    }

    return Map<String, dynamic>.from(customer);
  }
  Future<Map<String, dynamic>> updateCustomer({
    required String customerAccessToken,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    const query = r'''
    mutation customerUpdate(
      $customerAccessToken: String!,
      $customer: CustomerUpdateInput!
    ) {
      customerUpdate(
        customerAccessToken: $customerAccessToken,
        customer: $customer
      ) {
        customer {
          id
          firstName
          lastName
          displayName
          email
          phone
        }

        customerUserErrors {
          field
          message
          code
        }
      }
    }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
      'customer': {
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final payload = data['data']?['customerUpdate'];

    if (payload == null) {
      throw Exception('Customer update failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }

    final updatedCustomer = payload['customer'];

    if (updatedCustomer == null) {
      throw Exception('Updated customer not found');
    }

    return Map<String, dynamic>.from(updatedCustomer);
  }
  Future<Map<String, dynamic>> createCustomerAddress({
    required String customerAccessToken,
    required String firstName,
    required String lastName,
    required String address1,
    String? address2,
    String? company,
    required String city,
    required String province,
    required String country,
    required String zip,
    required String phone,
  }) async {
    const query = r'''
    mutation customerAddressCreate(
      $customerAccessToken: String!,
      $address: MailingAddressInput!
    ) {
      customerAddressCreate(
        customerAccessToken: $customerAccessToken,
        address: $address
      ) {
        customerAddress {
          id
          firstName
          lastName
          address1
          address2
          city
          province
          country
          zip
          phone
          company
          formatted
        }

        customerUserErrors {
          field
          message
          code
        }
      }
    }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
      'address': {
        'firstName': firstName,
        'lastName': lastName,
        'address1': address1,
        'address2': address2,
        'company': company,
        'city': city,
        'province': province,
        'country': country,
        'zip': zip,
        'phone': phone,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final payload = data['data']?['customerAddressCreate'];

    if (payload == null) {
      throw Exception('Address creation failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }

    final address = payload['customerAddress'];

    if (address == null) {
      throw Exception('Address was not created');
    }

    return Map<String, dynamic>.from(address);
  }
  Future<void> setDefaultCustomerAddress({
    required String customerAccessToken,
    required String addressId,
  }) async {

    const query = r'''
    mutation customerDefaultAddressUpdate(
      $customerAccessToken: String!,
      $addressId: ID!
    ) {
      customerDefaultAddressUpdate(
        customerAccessToken: $customerAccessToken,
        addressId: $addressId
      ) {
        customer {
          id
          defaultAddress {
            id
          }
        }

        customerUserErrors {
          field
          message
          code
        }
      }
    }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
      'addressId': addressId,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final payload =
    data['data']?['customerDefaultAddressUpdate'];

    if (payload == null) {
      throw Exception('Default address update failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }

    if (payload['customer'] == null) {
      throw Exception('Customer data not returned');
    }
  }
  Future<void> deleteCustomerAddress({
    required String customerAccessToken,
    required String addressId,
  }) async {

    const query = r'''
    mutation customerAddressDelete(
      $customerAccessToken: String!,
      $id: ID!
    ) {
      customerAddressDelete(
        customerAccessToken: $customerAccessToken,
        id: $id
      ) {
        deletedCustomerAddressId

        customerUserErrors {
          field
          message
          code
        }
      }
    }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
      'id': addressId,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final payload =
    data['data']?['customerAddressDelete'];

    if (payload == null) {
      throw Exception('Address deletion failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }

    final deletedAddressId =
    payload['deletedCustomerAddressId'];

    if (deletedAddressId == null) {
      throw Exception('Address was not deleted');
    }
  }

  Future<Map<String, dynamic>> updateCustomerAddress({
    required String customerAccessToken,
    required String addressId,
    required String firstName,
    required String lastName,
    required String address1,
    String? address2,
    String? company,
    required String city,
    required String province,
    required String country,
    required String zip,
    required String phone,
  }) async {

    const query = r'''
  mutation customerAddressUpdate(
    $customerAccessToken: String!,
    $id: ID!,
    $address: MailingAddressInput!
  ) {
    customerAddressUpdate(
      customerAccessToken: $customerAccessToken,
      id: $id,
      address: $address
    ) {
      customerAddress {
        id
        firstName
        lastName
        address1
        address2
        city
        province
        country
        zip
        phone
        company
        formatted
      }

      customerUserErrors {
        field
        message
        code
      }
    }
  }
  ''';

    final variables = {
      'customerAccessToken': customerAccessToken,
      'id': addressId,
      'address': {
        'firstName': firstName,
        'lastName': lastName,
        'address1': address1,
        'address2': address2,
        'company': company,
        'city': city,
        'province': province,
        'country': country,
        'zip': zip,
        'phone': phone,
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

    final graphQLErrors = data['errors'] as List? ?? [];

    if (graphQLErrors.isNotEmpty) {
      throw Exception(graphQLErrors.first['message']);
    }

    final payload =
    data['data']?['customerAddressUpdate'];

    if (payload == null) {
      throw Exception('Address update failed');
    }

    final errors = payload['customerUserErrors'] ?? [];

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }

    final updatedAddress = payload['customerAddress'];

    if (updatedAddress == null) {
      throw Exception('Updated address not found');
    }

    return Map<String, dynamic>.from(updatedAddress);
  }

}