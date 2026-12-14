import 'package:zeeyou/models/color_shade.dart';
import 'package:zeeyou/widgets/message_bubble.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zeeyou/l10n/app_localizations.dart';

class ChatMessages extends StatefulWidget {
  const ChatMessages({
    super.key,
    required this.chatCollectionRef,
    this.color,
  });

  final CollectionReference<Map<String, dynamic>> chatCollectionRef;
  final ColorShade? color;

  @override
  State<ChatMessages> createState() => _ChatMessagesState();
}

class _ChatMessagesState extends State<ChatMessages> {
  // created once: a rebuild (e.g. coming back from a chat) must not resubscribe and flash the list
  late final _messages =
      widget.chatCollectionRef.orderBy('createdAt', descending: true).snapshots();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authenticatedUser = FirebaseAuth.instance.currentUser!;

    return StreamBuilder(
      stream: _messages,
      builder: (ctx, chatSnapshots) {
        if (chatSnapshots.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!chatSnapshots.hasData || chatSnapshots.data!.docs.isEmpty) {
          return Center(
            child: Text(l10n.noMessagesForNow),
          );
        }

        if (chatSnapshots.hasError) {
          return Center(
            child: Text(l10n.errorPlaceHolder + chatSnapshots.error.toString()),
          );
        }

        final loadedMessages = chatSnapshots.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.only(
            bottom: 40,
            left: 13,
            right: 13,
          ),
          reverse: true,
          itemCount: loadedMessages.length,
          itemBuilder: (ctx, index) {
            final messageId = loadedMessages[index].id;
            final chatMessage = loadedMessages[index].data();
            final nextChatMessage = index + 1 < loadedMessages.length
                ? loadedMessages[index + 1].data()
                : null;

            final currentMessageUserId = chatMessage['userId'];
            final nextMessageUserId =
                nextChatMessage != null ? nextChatMessage['userId'] : null;
            final nextUserIsSame = nextMessageUserId == currentMessageUserId;

            if (nextUserIsSame) {
              return MessageBubble.next(
                chatCollectionRef: widget.chatCollectionRef,
                message: chatMessage['text'],
                messageId: messageId,
                isMessageLiked: chatMessage['isLiked'],
                isMe: authenticatedUser.uid == currentMessageUserId,
                color: widget.color,
              );
            } else {
              return MessageBubble.first(
                chatCollectionRef: widget.chatCollectionRef,
                userImage: chatMessage['userImage'],
                username: chatMessage['username'],
                message: chatMessage['text'],
                messageId: messageId,
                isMessageLiked: chatMessage['isLiked'],
                isMe: authenticatedUser.uid == currentMessageUserId,
                color: widget.color,
              );
            }
          },
        );
      },
    );
  }
}
