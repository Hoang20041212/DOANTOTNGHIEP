import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/data/chat_controller.dart';
import 'package:social_commerce_app/models/chat_user.dart';
import 'package:social_commerce_app/models/conversation.dart';
import 'package:social_commerce_app/widgets/chat/create_group_sheet.dart';
import 'package:social_commerce_app/widgets/chat/group_info_panel.dart';

void main() {
  test(
    'group conversation parses metadata, roles, and empty member list safely',
    () {
      final conversation = Conversation.fromJson({
        'id': 'group-1',
        'type': 'group',
        'name': 'Lume Team',
        'description': 'Phase 11.5',
        'created_by': 'owner',
        'member_count': 3,
        'current_user_role': 'admin',
        'members': [
          {
            'id': 'owner',
            'display_name': 'Owner',
            'username': 'owner',
            'role': 'owner',
          },
          {'id': 'me', 'display_name': 'Me', 'username': 'me', 'role': 'admin'},
        ],
      }, currentUserId: 'me');

      expect(conversation.isGroup, isTrue);
      expect(conversation.displayName, 'Lume Team');
      expect(conversation.canManage, isTrue);
      expect(conversation.memberCount, 3);
      expect(conversation.members.first.role, 'owner');

      final empty = Conversation.fromJson({
        'id': 'empty',
        'type': 'group',
        'members': <Object>[],
      }, currentUserId: 'me');
      expect(empty.participantId, isEmpty);
    },
  );

  test(
    'local controller creates and selects a group without changing direct chat',
    () async {
      final controller = ChatController();
      final members = controller.users
          .where((user) => user.id != controller.currentUserId)
          .take(2)
          .map((user) => user.id)
          .toList();
      final id = await controller.createGroup('Product Team', members);

      expect(controller.selectedConversationId, id);
      expect(controller.selectedConversation?.displayName, 'Product Team');
      expect(controller.selectedConversation?.isOwner, isTrue);
      expect(
        controller.conversations.where((item) => !item.isGroup),
        isNotEmpty,
      );
      controller.dispose();
    },
  );

  testWidgets('create group sheet requires a name and at least two members', (
    tester,
  ) async {
    final users = List.generate(
      3,
      (index) => ChatUser(
        id: 'u$index',
        displayName: 'User $index',
        username: 'user$index',
      ),
    );
    String? createdName;
    List<String>? createdMembers;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CreateGroupSheet(
            users: users,
            onCreate: (name, members) async {
              createdName = name;
              createdMembers = members;
            },
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('create-group-submit')),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(
      find.byKey(const ValueKey('group-name-field')),
      'Core Team',
    );
    await tester.tap(find.byKey(const ValueKey('group-member-u0')));
    await tester.tap(find.byKey(const ValueKey('group-member-u1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('create-group-submit')));
    await tester.pump();

    expect(createdName, 'Core Team');
    expect(createdMembers, containsAll(['u0', 'u1']));
  });

  testWidgets('group info shows member roles and owner management actions', (
    tester,
  ) async {
    final controller = ChatController();
    final conversation = Conversation(
      id: 'group',
      participantId: 'member',
      lastMessageText: 'Hello',
      lastMessageAt: DateTime(2026),
      isGroup: true,
      name: 'Design Team',
      memberCount: 2,
      currentUserRole: 'owner',
      members: const [
        ChatUser(
          id: 'owner',
          displayName: 'Owner',
          username: 'owner',
          role: 'owner',
        ),
        ChatUser(id: 'member', displayName: 'Member', username: 'member'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GroupInfoPanel(
            controller: controller,
            conversation: conversation,
          ),
        ),
      ),
    );

    expect(find.text('Design Team'), findsOneWidget);
    expect(find.text('Chủ nhóm'), findsOneWidget);
    expect(find.text('Đổi tên'), findsOneWidget);
    expect(find.text('Thêm thành viên'), findsOneWidget);
    controller.dispose();
  });
}
