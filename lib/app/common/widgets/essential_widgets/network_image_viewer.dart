// import 'dart:typed_data';
// import 'dart:ui';

// import 'package:cached_network_image/cached_network_image.dart';
// import 'package:flutter/material.dart';
// import 'package:news_online/app/constants/essential_constants.dart';
// import 'package:news_online/app/functions/api_functions/global_api_function.dart';

// import 'custom_loader.dart';

// class NetworkImageViewer extends StatelessWidget {
//   const NetworkImageViewer({
//     Key? key,
//     required this.imageUrl,
//     this.height,
//     this.width,
//     this.fit = BoxFit.cover,
//     this.getImageData,
//   }) : super(key: key);

//   final String? imageUrl;
//   final double? height;
//   final double? width;
//   final BoxFit fit;
//   final Function(ByteData)? getImageData;

//   @override
//   Widget build(BuildContext context) {
//     return FutureBuilder<String?>(
//         future: checkImageURL(imageUrl),
//         builder: (context, snapshot) {
//           if (snapshot.connectionState == ConnectionState.done) {
//             if (snapshot.hasData && snapshot.data != null) {
//               return CachedNetworkImage(
//                 fit: fit,
//                 imageUrl: snapshot.data ?? EssentialImages.errorImage,
//                 placeholder: (context, url) => Container(
//                   decoration: const BoxDecoration(color: Colors.grey),
//                 ),
//                 errorWidget: (context, url, error) => const Center(
//                     child: Icon(
//                   Icons.error,
//                   size: 30,
//                   color: Colors.redAccent,
//                 )),
//                 imageBuilder: (context, imageProvider) {
//                   imageProvider
//                       .obtainKey(createLocalImageConfiguration(context))
//                       .then((value) {
//                     imageProvider.load(value, (bytes,
//                         {allowUpscaling: true,
//                         cacheHeight: 200,
//                         cacheWidth: 200}) async {
//                       Uint8List asUint8List = bytes.buffer.asUint8List();
//                       if (getImageData != null) {
//                         getImageData!(asUint8List.buffer.asByteData());
//                       }
//                       return instantiateImageCodec(asUint8List);
//                     });
//                   });

//                   return Image(
//                     height: height,
//                     width: width,
//                     fit: BoxFit.cover,
//                     image: imageProvider,
//                   );
//                 },
//               );
//             } else {
//               return const Center(
//                 child: Icon(
//                   Icons.broken_image,
//                   color: Colors.redAccent,
//                   size: 30,
//                 ),
//               );
//             }
//           }
//           return const CustomLoader();
//         });
//   }
// }
