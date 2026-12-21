using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Nabd.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AiSummaryAttempts : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "SummaryAttempts",
                table: "ConversationReviews",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<DateTime>(
                name: "SummaryRequestedAt",
                table: "ConversationReviews",
                type: "datetime2",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "SummaryAttempts",
                table: "ConversationReviews");

            migrationBuilder.DropColumn(
                name: "SummaryRequestedAt",
                table: "ConversationReviews");
        }
    }
}
