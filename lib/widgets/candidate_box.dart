import 'package:flutter/material.dart';

class CandidateBox extends StatelessWidget {
  final String? avatarUrl;
  final String  name;
  final String? description;
  final VoidCallback? onTap;
  final double? height;
  final bool   selected;

  const CandidateBox({
    super.key,
    required this.name,
    this.avatarUrl,
    this.description,
    this.onTap,
    this.height,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(color: Colors.indigo, width: 3)
              : null,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.indigo.shade200, Colors.blue.shade100],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: Colors.white,
              backgroundImage: (avatarUrl?.isNotEmpty ?? false)
                  ? NetworkImage(avatarUrl!)
                  : null,
              child: (avatarUrl?.isEmpty ?? true)
                  ? const Icon(Icons.person, size: 40, color: Colors.indigo)
                  : null,
            ),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.indigo,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (description != null && description!.isNotEmpty)
              Text(
                description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13),
              ),
          ],
        ),
      ),
    );
  }
}
