<?php

namespace Tests\Feature;

use App\Events\ConversationDelivered;
use App\Events\ConversationRead;
use App\Events\MessageDeleted;
use App\Events\MessageReactionUpdated;
use App\Events\MessageSent;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\PostMedia;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Tests\TestCase;

class ChatApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_direct_conversation_is_created_once(): void
    {
        [$first, $second] = User::factory(2)->create();
        $token = $this->tokenFor($first);
        $payload = ['type' => 'direct', 'member_ids' => [$second->id]];
        $created = $this->withToken($token)->postJson('/api/v1/conversations', $payload)->assertCreated();
        $existing = $this->withToken($token)->postJson('/api/v1/conversations', $payload)->assertOk();
        $this->assertSame($created->json('data.id'), $existing->json('data.id'));
        $this->assertDatabaseCount('conversations', 1);
        $this->assertDatabaseCount('conversation_members', 2);
    }

    public function test_non_member_cannot_view_or_send_messages(): void
    {
        [$first, $second, $outsider] = User::factory(3)->create();
        $conversation = $this->conversation($first, $second);
        $token = $this->tokenFor($outsider);
        $this->withToken($token)->getJson("/api/v1/conversations/{$conversation->id}/messages")->assertForbidden();
        $this->withToken($token)->postJson("/api/v1/conversations/{$conversation->id}/messages", ['type' => 'text', 'content' => 'No'])->assertForbidden();
    }

    public function test_text_reply_and_cursor_history_persist(): void
    {
        Event::fake([MessageSent::class]);
        [$first, $second] = User::factory(2)->create();
        $conversation = $this->conversation($first, $second);
        $token = $this->tokenFor($first);
        $message = $this->withToken($token)->postJson("/api/v1/conversations/{$conversation->id}/messages", ['type' => 'text', 'content' => 'Xin chao'])->assertCreated();
        $reply = $this->withToken($token)->postJson("/api/v1/conversations/{$conversation->id}/messages", ['type' => 'text', 'content' => 'Reply', 'reply_to_message_id' => $message->json('data.id')])->assertCreated();
        $this->assertSame($message->json('data.id'), $reply->json('data.reply_to.id'));
        $history = $this->withToken($token)->getJson("/api/v1/conversations/{$conversation->id}/messages?limit=1")->assertOk()->assertJsonCount(1, 'data');
        $this->assertTrue($history->json('meta.has_more'));
        $this->assertDatabaseHas('messages', ['id' => $message->json('data.id'), 'content' => 'Xin chao']);
        Event::assertDispatched(MessageSent::class, 2);
    }

    public function test_rest_send_succeeds_when_reverb_is_offline(): void
    {
        [$first, $second] = User::factory(2)->create();
        $conversation = $this->conversation($first, $second);
        $this->withToken($this->tokenFor($first))
            ->postJson("/api/v1/conversations/{$conversation->id}/messages", ['type' => 'text', 'content' => 'REST fallback'])
            ->assertCreated()
            ->assertJsonPath('data.content', 'REST fallback');
        $this->assertDatabaseHas('messages', ['conversation_id' => $conversation->id, 'content' => 'REST fallback']);
    }

    public function test_reply_must_belong_to_same_conversation(): void
    {
        [$first, $second, $third] = User::factory(3)->create();
        $one = $this->conversation($first, $second);
        $two = $this->conversation($first, $third);
        $foreign = Message::create(['conversation_id' => $two->id, 'sender_id' => $first->id, 'type' => 'text', 'content' => 'Other']);
        $this->withToken($this->tokenFor($first))->postJson("/api/v1/conversations/{$one->id}/messages", ['type' => 'text', 'content' => 'Bad reply', 'reply_to_message_id' => $foreign->id])->assertUnprocessable();
    }

    public function test_image_requires_owned_temporary_media(): void
    {
        Event::fake([MessageSent::class]);
        [$first, $second] = User::factory(2)->create();
        $conversation = $this->conversation($first, $second);
        $media = PostMedia::create(['user_id' => $first->id, 'type' => 'image', 'provider' => 'cloudinary', 'public_id' => 'chat/test', 'url' => 'https://example.com/chat.jpg', 'status' => 'temporary', 'sort_order' => 0]);
        $response = $this->withToken($this->tokenFor($first))->postJson("/api/v1/conversations/{$conversation->id}/messages", ['type' => 'image', 'media_id' => $media->id])->assertCreated();
        $this->assertSame($media->id, $response->json('data.media.id'));
        $this->assertDatabaseHas('post_media', ['id' => $media->id, 'status' => 'attached_message']);
    }

    public function test_only_sender_can_soft_delete(): void
    {
        Event::fake([MessageDeleted::class]);
        [$first, $second] = User::factory(2)->create();
        $conversation = $this->conversation($first, $second);
        $message = Message::create(['conversation_id' => $conversation->id, 'sender_id' => $first->id, 'type' => 'text', 'content' => 'Delete me']);
        $this->withToken($this->tokenFor($second))->deleteJson("/api/v1/messages/{$message->id}")->assertForbidden();
        $this->withToken($this->tokenFor($first))->deleteJson("/api/v1/messages/{$message->id}")->assertNoContent();
        $this->assertSoftDeleted('messages', ['id' => $message->id]);
    }

    public function test_reaction_is_one_per_user_and_broadcast(): void
    {
        Event::fake([MessageReactionUpdated::class]);
        [$first, $second] = User::factory(2)->create();
        $message = Message::create(['conversation_id' => $this->conversation($first, $second)->id, 'sender_id' => $first->id, 'type' => 'text', 'content' => 'React']);
        $token = $this->tokenFor($second);
        $this->withToken($token)->postJson("/api/v1/messages/{$message->id}/reactions", ['reaction' => 'heart'])->assertCreated();
        $this->withToken($token)->postJson("/api/v1/messages/{$message->id}/reactions", ['reaction' => 'laugh'])->assertCreated();
        $this->assertDatabaseCount('message_reactions', 1);
        $this->withToken($token)->deleteJson("/api/v1/messages/{$message->id}/reactions/laugh")->assertNoContent();
        $this->assertDatabaseCount('message_reactions', 0);
        Event::assertDispatched(MessageReactionUpdated::class, 3);
    }

    public function test_mark_read_updates_unread_count_and_broadcasts(): void
    {
        Event::fake([ConversationRead::class]);
        [$first, $second] = User::factory(2)->create();
        $conversation = $this->conversation($first, $second);
        $message = Message::create(['conversation_id' => $conversation->id, 'sender_id' => $first->id, 'type' => 'text', 'content' => 'Unread']);
        $conversation->update(['last_message_id' => $message->id]);
        $token = $this->tokenFor($second);
        $this->withToken($token)->getJson('/api/v1/conversations')->assertJsonPath('data.0.unread_count', 1);
        $this->withToken($token)->postJson("/api/v1/conversations/{$conversation->id}/read", ['last_read_message_id' => $message->id])->assertOk();
        $this->withToken($token)->getJson('/api/v1/conversations')->assertJsonPath('data.0.unread_count', 0);
        $this->assertDatabaseHas('conversation_members', [
            'conversation_id' => $conversation->id,
            'user_id' => $second->id,
            'last_read_message_id' => $message->id,
            'last_delivered_message_id' => $message->id,
        ]);
        Event::assertDispatched(ConversationRead::class);
    }

    public function test_recipient_marks_message_delivered_without_reading_it(): void
    {
        Event::fake([ConversationDelivered::class]);
        [$sender, $recipient] = User::factory(2)->create();
        $conversation = $this->conversation($sender, $recipient);
        $message = Message::create(['conversation_id' => $conversation->id, 'sender_id' => $sender->id, 'type' => 'text', 'content' => 'Notification only']);
        $conversation->update(['last_message_id' => $message->id]);

        $this->withToken($this->tokenFor($recipient))
            ->postJson("/api/v1/conversations/{$conversation->id}/delivered", ['last_delivered_message_id' => $message->id])
            ->assertOk()
            ->assertJsonPath('data.last_delivered_message_id', $message->id);

        $this->assertDatabaseHas('conversation_members', [
            'conversation_id' => $conversation->id,
            'user_id' => $recipient->id,
            'last_delivered_message_id' => $message->id,
            'last_read_message_id' => null,
        ]);
        Event::assertDispatched(ConversationDelivered::class);

        $this->withToken($this->tokenFor($sender))
            ->getJson('/api/v1/conversations')
            ->assertJsonPath('data.0.other_last_delivered_message_id', $message->id)
            ->assertJsonPath('data.0.other_last_read_message_id', null);
    }

    public function test_private_channel_authorizes_only_members(): void
    {
        [$first, $second, $outsider] = User::factory(3)->create();
        $conversation = $this->conversation($first, $second);
        $this->withToken($this->tokenFor($first))->postJson('/api/v1/broadcasting/auth', ['socket_id' => '1.1', 'channel_name' => "private-conversation.{$conversation->id}"])->assertOk();
        $this->withToken($this->tokenFor($outsider))->postJson('/api/v1/broadcasting/auth', ['socket_id' => '1.2', 'channel_name' => "private-conversation.{$conversation->id}"])->assertForbidden();
    }

    private function conversation(User $first, User $second): Conversation
    {
        $conversation = Conversation::create(['type' => 'direct', 'direct_key' => Conversation::directKey($first->id, $second->id)]);
        $conversation->members()->attach([$first->id => ['joined_at' => now()], $second->id => ['joined_at' => now()]]);

        return $conversation;
    }
}
