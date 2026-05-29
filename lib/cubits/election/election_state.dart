import 'package:equatable/equatable.dart';

import '../../models/election_model.dart';

class ElectionState extends Equatable {
  final List<ElectionModel> myElections;
  final List<ElectionModel> invitedElections;
  final Set<String> votedElectionIds;
  final ElectionModel? current;
  final bool loading;

  const ElectionState({
    this.myElections = const [],
    this.invitedElections = const [],
    this.votedElectionIds = const {},
    this.current,
    this.loading = false,
  });

  static const initial = ElectionState();

  bool hasVoted(String electionId) => votedElectionIds.contains(electionId);

  ElectionState copyWith({
    List<ElectionModel>? myElections,
    List<ElectionModel>? invitedElections,
    Set<String>? votedElectionIds,
    ElectionModel? current,
    bool clearCurrent = false,
    bool? loading,
  }) {
    return ElectionState(
      myElections:      myElections      ?? this.myElections,
      invitedElections: invitedElections ?? this.invitedElections,
      votedElectionIds: votedElectionIds ?? this.votedElectionIds,
      current:          clearCurrent ? null : (current ?? this.current),
      loading:          loading ?? this.loading,
    );
  }

  @override
  List<Object?> get props =>
      [myElections, invitedElections, votedElectionIds, current, loading];
}
