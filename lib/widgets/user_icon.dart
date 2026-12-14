import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zeeyou/tools/user_manager.dart';
import 'package:zeeyou/widgets/big_user_image.dart';

class UserIcon extends StatefulWidget {
  const UserIcon({super.key});

  @override
  State<UserIcon> createState() => _UserIconState();
}

class _UserIconState extends State<UserIcon> {
  late final _url = getUrl(); // fetched once, not on every rebuild

  Future<String> getUrl() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? urlInStorage = prefs.getString('currentUserImageUrl_$loggedUserId');
    if (urlInStorage != null) {
      return urlInStorage;
    } else {
      final user = await FirebaseFirestore.instance
          .collection('users')
          .doc(loggedUserId)
          .get();
      String downloadUrl = user.data()?['image_url'] ?? defaultUserImageUrl;
      prefs.setString('currentUserImageUrl_$loggedUserId', downloadUrl);
      return downloadUrl;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      initialData: null,
      future: _url,
      builder: (ctx, data) => GestureDetector(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: data.data == null
              ? const CircularProgressIndicator()
              : GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(PageRouteBuilder(
                        opaque: false,
                        transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
                        pageBuilder: (_, __, ___) =>
                            (BigUserImage(imageUrl: data.data!))));
                  },
                  child: Hero(
                      tag: data.data!,
                      child: CircleAvatar(
                        backgroundImage: const NetworkImage(defaultUserImageUrl),
                        onForegroundImageError: (_, __) {},
                        foregroundImage: CachedNetworkImageProvider(data.data!),
                      )),
                ),
        ),
      ),
    );
  }
}
