import 'package:equatable/equatable.dart';

import '../../models/organization_model.dart';

class OrganizationState extends Equatable {
  final List<OrganizationModel> organizations;
  final bool loading;

  const OrganizationState({
    this.organizations = const [],
    this.loading = false,
  });

  static const initial = OrganizationState();

  OrganizationModel? byId(String id) {
    for (final o in organizations) {
      if (o.id == id) return o;
    }
    return null;
  }

  OrganizationState copyWith({
    List<OrganizationModel>? organizations,
    bool? loading,
  }) {
    return OrganizationState(
      organizations: organizations ?? this.organizations,
      loading:       loading ?? this.loading,
    );
  }

  @override
  List<Object?> get props => [organizations, loading];
}
