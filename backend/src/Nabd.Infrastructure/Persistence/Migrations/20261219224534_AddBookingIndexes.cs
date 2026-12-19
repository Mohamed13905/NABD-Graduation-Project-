using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Nabd.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBookingIndexes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateIndex(
                name: "UX_QueueTickets_InConsultation",
                table: "QueueTickets",
                columns: new[] { "DoctorId", "Day" },
                unique: true,
                filter: "[Status] = 'in_consultation'");

            migrationBuilder.CreateIndex(
                name: "IX_Payments_ProviderOrderId",
                table: "Payments",
                column: "ProviderOrderId",
                unique: true,
                filter: "[ProviderOrderId] IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "UX_QueueTickets_InConsultation",
                table: "QueueTickets");

            migrationBuilder.DropIndex(
                name: "IX_Payments_ProviderOrderId",
                table: "Payments");
        }
    }
}
