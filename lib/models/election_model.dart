class ElectionModel {
  final String  id;
  final String  organizationId;
  final String  ownerId;
  final String  title;
  final String? description;
  final DateTime startAt;
  final DateTime endAt;
  final String  status;
  final bool    hideLiveResults;
  final DateTime? closedAt;
  final Map<String, dynamic>? finalResults;
  final int?    totalVotes;
  final DateTime createdAt;

  const ElectionModel({
    required this.id,
    required this.organizationId,
    required this.ownerId,
    required this.title,
    this.description,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.hideLiveResults,
    this.closedAt,
    this.finalResults,
    this.totalVotes,
    required this.createdAt,
  });

  factory ElectionModel.fromJson(Map<String, dynamic> json) {
    return ElectionModel(
      id:              json['id']              as String,
      organizationId:  json['organization_id'] as String,
      ownerId:         json['owner_id']        as String,
      title:           json['title']           as String,
      description:     json['description']     as String?,
      startAt:         DateTime.parse(json['start_at'] as String),
      endAt:           DateTime.parse(json['end_at']   as String),
      status:          json['status']          as String,
      hideLiveResults: (json['hide_live_results'] as bool?) ?? true,
      closedAt: json['closed_at'] != null
          ? DateTime.parse(json['closed_at'] as String) : null,
      finalResults: json['final_results'] as Map<String, dynamic>?,
      totalVotes:   json['total_votes']   as int?,
      createdAt:    DateTime.parse(json['created_at'] as String),
    );
  }

  bool get isDraft  => status == 'draft';
  bool get isOpen   => status == 'open';
  bool get isClosed => status == 'closed';
}
