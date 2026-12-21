using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Nabd.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class MessageFilesAndArticleCovers : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "MedicalFileId",
                table: "DirectMessages",
                type: "uniqueidentifier",
                nullable: true);

            migrationBuilder.AlterColumn<Guid>(
                name: "SpecialtyId",
                table: "Articles",
                type: "uniqueidentifier",
                nullable: true,
                oldClrType: typeof(Guid),
                oldType: "uniqueidentifier");

            migrationBuilder.AddColumn<string>(
                name: "CoverContentType",
                table: "Articles",
                type: "varchar(32)",
                unicode: false,
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CoverKey",
                table: "Articles",
                type: "varchar(32)",
                unicode: false,
                maxLength: 32,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_DirectMessages_TenantId_MedicalFileId",
                table: "DirectMessages",
                columns: new[] { "TenantId", "MedicalFileId" });

            migrationBuilder.AddForeignKey(
                name: "FK_DirectMessages_MedicalFiles_TenantId_MedicalFileId",
                table: "DirectMessages",
                columns: new[] { "TenantId", "MedicalFileId" },
                principalTable: "MedicalFiles",
                principalColumns: new[] { "TenantId", "Id" },
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_DirectMessages_MedicalFiles_TenantId_MedicalFileId",
                table: "DirectMessages");

            migrationBuilder.DropIndex(
                name: "IX_DirectMessages_TenantId_MedicalFileId",
                table: "DirectMessages");

            migrationBuilder.DropColumn(
                name: "MedicalFileId",
                table: "DirectMessages");

            migrationBuilder.DropColumn(
                name: "CoverContentType",
                table: "Articles");

            migrationBuilder.DropColumn(
                name: "CoverKey",
                table: "Articles");

            migrationBuilder.AlterColumn<Guid>(
                name: "SpecialtyId",
                table: "Articles",
                type: "uniqueidentifier",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
                oldClrType: typeof(Guid),
                oldType: "uniqueidentifier",
                oldNullable: true);
        }
    }
}
