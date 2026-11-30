import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Converts recognizable failures into a safe explanation and a next step.
String userErrorMessage(Object error, {String action = 'Permintaan'}) {
  if (error is TimeoutException) {
    return '$action terlalu lama. Periksa koneksi dan coba lagi.';
  }
  if (error is SocketException ||
      error is HttpException ||
      error.runtimeType.toString() == 'ClientException') {
    return '$action belum berhasil karena koneksi terganggu. Periksa internet dan coba lagi.';
  }
  if (error is PlatformException) {
    final code = error.code.toLowerCase();
    if (code.contains('permission') || code.contains('denied')) {
      return 'Izin perangkat belum diberikan. Periksa izin aplikasi di pengaturan lalu coba lagi.';
    }
    return '$action belum berhasil di perangkat ini. Coba lagi; jika masih terjadi, hubungi admin.';
  }
  if (error is AuthRetryableFetchException) {
    return '$action belum berhasil karena layanan autentikasi tidak dapat dijangkau. Periksa koneksi dan coba lagi.';
  }
  if (error is AuthException) {
    if (error.code == 'invalid_credentials') {
      return 'Data masuk tidak sesuai. Periksa NIM dan kata sandi lalu coba lagi.';
    }
    if (error.code == 'weak_password') {
      return 'Kata sandi belum memenuhi syarat keamanan. Gunakan kata sandi yang lebih kuat lalu coba lagi.';
    }
    if (error.statusCode == '429') {
      return 'Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.';
    }
    if (error.statusCode == '401' || error.statusCode == '403') {
      return 'Sesi atau akses akun tidak valid. Masuk kembali atau hubungi admin jika masalah berlanjut.';
    }
    return '$action belum berhasil. Periksa data akun dan coba lagi; hubungi admin jika masalah berlanjut.';
  }
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42501' ||
        code == 'PGRST301' ||
        code == 'PGRST303' ||
        code == '28000') {
      return 'Sesi atau izin akses tidak sesuai. Masuk kembali; jika masih gagal, hubungi admin.';
    }
    if (code == '23502' || code == '23514' || code.startsWith('22')) {
      return 'Data belum memenuhi ketentuan. Periksa isian lalu coba lagi; hubungi admin jika masih gagal.';
    }
    if (code == '23505') {
      return 'Data sudah digunakan. Periksa kembali isian dan gunakan nilai lain.';
    }
    if (code == '23503') {
      return 'Data masih terkait dengan data lain. Periksa keterkaitannya atau hubungi admin.';
    }
    return '$action belum berhasil karena layanan data mengalami kendala. Coba lagi beberapa saat; hubungi admin jika masih terjadi.';
  }
  if (error is FunctionException) {
    if (error.status == 400 || error.status == 422) {
      return '$action belum berhasil karena data belum sesuai. Periksa isian dan coba lagi.';
    }
    if (error.status == 401 || error.status == 403) {
      return 'Sesi atau izin akses tidak sesuai. Masuk kembali; jika masih gagal, hubungi admin.';
    }
    if (error.status == 429) {
      return 'Terlalu banyak permintaan. Tunggu beberapa saat lalu coba lagi.';
    }
    return '$action belum berhasil karena layanan sedang mengalami kendala. Coba lagi beberapa saat; hubungi admin jika masih terjadi.';
  }
  if (error is StorageException) {
    if (error.statusCode == '401' || error.statusCode == '403') {
      return 'Berkas tidak dapat diakses karena sesi atau izin. Masuk kembali atau hubungi admin.';
    }
    if (error.statusCode == '413') {
      return 'Ukuran berkas terlalu besar. Pilih berkas yang lebih kecil lalu coba lagi.';
    }
    return '$action belum berhasil karena penyimpanan bermasalah. Coba lagi; hubungi admin jika masih terjadi.';
  }
  if (error is FormatException) {
    return 'Data yang diterima tidak sesuai. Coba lagi atau hubungi admin jika masalah berlanjut.';
  }
  return '$action belum berhasil. Coba lagi; jika masalah berlanjut, hubungi admin.';
}

/// Keeps concise domain feedback already prepared by repositories, while
/// routing technical errors through the safe classifier.
String operationErrorMessage(Object error, {String action = 'Permintaan'}) {
  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    final message = text.substring('Exception: '.length).trim();
    final unsafe = RegExp(
      r'(postgres|sql|exception|stack|token|password|https?://|[{}\[\]])',
      caseSensitive: false,
    );
    if (message.isNotEmpty &&
        message.length <= 140 &&
        !unsafe.hasMatch(message)) {
      return message;
    }
  }
  return userErrorMessage(error, action: action);
}
