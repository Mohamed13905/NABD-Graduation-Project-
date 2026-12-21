using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Nabd.Application.Live;
using Nabd.Domain.Identity;
using Nabd.Infrastructure.Security;

namespace Nabd.WebApi;

/// <summary>
/// Browsers only listen here. The verified token decides the groups, and there is no method to join another one.
/// </summary>
[Authorize]
public abstract class LiveHub : Hub
{
    public static string UserGroup(string userId) => $"user:{userId}";
    public static string AdminGroup(string tenantId) => $"admins:{tenantId}";

    public override async Task OnConnectedAsync()
    {
        string Claim(string type) => Context.User?.FindFirst(type)?.Value ?? throw new HubException("Sign in again.");
        await Groups.AddToGroupAsync(Context.ConnectionId, UserGroup(Claim(NabdClaims.UserId)));
        if (Claim(NabdClaims.Role) is nameof(UserRole.Admin) or nameof(UserRole.PlatformAdmin))
            await Groups.AddToGroupAsync(Context.ConnectionId, AdminGroup(Claim(NabdClaims.Tenant)));
        await base.OnConnectedAsync();
    }
}

public sealed class QueueHub : LiveHub;
public sealed class NotificationsHub : LiveHub;
public sealed class ConversationsHub : LiveHub;
public sealed class ChatHub : LiveHub;

internal sealed class LiveUpdates(
    IHubContext<QueueHub> queue, IHubContext<NotificationsHub> notifications, IHubContext<ConversationsHub> conversations, IHubContext<ChatHub> chat) : ILiveUpdates
{
    public Task SendAsync(LiveChannel channel, IReadOnlyCollection<Guid> userIds, string message, object payload) =>
        Clients(channel).Groups(userIds.Select(id => LiveHub.UserGroup(id.ToString()))).SendAsync(message, payload);

    public Task SendToAdminsAsync(LiveChannel channel, Guid tenantId, string message, object payload) =>
        Clients(channel).Group(LiveHub.AdminGroup(tenantId.ToString())).SendAsync(message, payload);

    private IHubClients Clients(LiveChannel channel) => channel switch
    {
        LiveChannel.Queue => queue.Clients,
        LiveChannel.Notifications => notifications.Clients,
        LiveChannel.Conversations => conversations.Clients,
        LiveChannel.Chat => chat.Clients,
        _ => throw new ArgumentOutOfRangeException(nameof(channel)),
    };
}
