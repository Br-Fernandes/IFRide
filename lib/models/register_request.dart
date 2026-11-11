class RegisterRequest {
  final String email;
  final String password;
  final String name;
  final String documentNumber; // CPF
  final String birthDate; // yyyy-MM-dd

  RegisterRequest({
    required this.email,
    required this.password,
    required this.name,
    required this.documentNumber,
    required this.birthDate,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
        'name': name,
        'documentNumber': documentNumber,
        'birthDate': birthDate,
      };
}
