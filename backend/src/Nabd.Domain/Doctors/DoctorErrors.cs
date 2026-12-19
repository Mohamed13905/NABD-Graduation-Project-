namespace Nabd.Domain.Doctors;

public static class DoctorErrors
{
    public static readonly Error WrongSpecialty = Error.Forbidden("doctor.wrong_specialty", "This is outside your specialty.");
    public static readonly Error Inactive = Error.Forbidden("doctor.inactive", "This doctor is not active.");
}
