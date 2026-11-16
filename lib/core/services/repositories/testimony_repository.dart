class TestimonySubmission {
  final String? name;
  final String? contact;
  final String? centreAttended;
  final String testimonyText;
  final bool canShare;

  const TestimonySubmission({
    this.name,
    this.contact,
    this.centreAttended,
    required this.testimonyText,
    required this.canShare,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'contact': contact,
      'centreAttended': centreAttended,
      'testimony': testimonyText,
      'canShare': canShare,
    };
  }
}

abstract class TestimonyRepository {
  Future<bool> submitTestimony(TestimonySubmission submission);
}

