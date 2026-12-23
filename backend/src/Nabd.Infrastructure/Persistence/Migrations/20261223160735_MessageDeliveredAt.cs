using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Nabd.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class MessageDeliveredAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "DeliveredAt",
                table: "DirectMessages",
                type: "datetime2",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DeliveredAt",
                table: "DirectMessages");
        }
    }
}
