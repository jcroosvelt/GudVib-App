import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'net_client.dart';

const canUseProxy = true;

http.Client platformClient() => IOClient(
  HttpClient()
    ..findProxy = (_) =>
        proxyAddress.isEmpty ? 'DIRECT' : 'PROXY $proxyAddress',
);
