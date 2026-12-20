using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Nabd.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class LinkAiReplies : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "InReplyToId",
                table: "ConversationMessages",
                type: "uniqueidentifier",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_ConversationMessages_ConversationId_InReplyToId",
                table: "ConversationMessages",
                columns: new[] { "ConversationId", "InReplyToId" },
                unique: true,
                filter: "[InReplyToId] IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_ConversationMessages_ConversationId_InReplyToId",
                table: "ConversationMessages");

            migrationBuilder.DropColumn(
                name: "InReplyToId",
                table: "ConversationMessages");
        }
    }
}
