class CandidateModel {
  final String  id;
  final String  electionId;
  final String  name;
  final String? description;
  final String? avatarUrl;
  final int     voteCount;
  final int     displayOrder;

  const CandidateModel({
    required this.id,
    required this.electionId,
    required this.name,
    this.description,
    this.avatarUrl,
    required this.voteCount,
    required this.displayOrder,
  });

  factory CandidateModel.fromJson(Map<String, dynamic> json) {
    return CandidateModel(
      id:           json['id']           as String,
      electionId:   json['election_id']  as String,
      name:         json['name']         as String,
      description:  json['description']  as String?,
      avatarUrl:    json['avatar_url']   as String?,
      voteCount:    (json['vote_count']    as int?) ?? 0,
      displayOrder: (json['display_order'] as int?) ?? 0,
    );
  }
}
