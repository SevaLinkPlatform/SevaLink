import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum SevaIllustrationKind {
  onsiteWork('assets/illustrations/onsite_work.svg'),
  workerUnavailable('assets/illustrations/worker_unavailable.svg'),
  roleCustomer('assets/illustrations/role_customer.svg'),
  roleSpecialist('assets/illustrations/role_specialist.svg'),
  emptyRequests('assets/illustrations/empty_requests.svg');

  const SevaIllustrationKind(this.assetPath);

  final String assetPath;
}

/// Brand-paletted Storyset-style spot illustration widget.
class SevaIllustration extends StatelessWidget {
  const SevaIllustration({
    super.key,
    this.kind,
    this.assetPath,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  }) : assert(
          kind != null || assetPath != null,
          'Either kind or assetPath must be provided.',
        );

  const SevaIllustration.onsiteWork({
    super.key,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  })  : kind = SevaIllustrationKind.onsiteWork,
        assetPath = null;

  const SevaIllustration.workerUnavailable({
    super.key,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  })  : kind = SevaIllustrationKind.workerUnavailable,
        assetPath = null;

  const SevaIllustration.roleCustomer({
    super.key,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  })  : kind = SevaIllustrationKind.roleCustomer,
        assetPath = null;

  const SevaIllustration.roleSpecialist({
    super.key,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  })  : kind = SevaIllustrationKind.roleSpecialist,
        assetPath = null;

  const SevaIllustration.emptyRequests({
    super.key,
    this.width,
    this.height = 140,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
  })  : kind = SevaIllustrationKind.emptyRequests,
        assetPath = null;

  final SevaIllustrationKind? kind;
  final String? assetPath;
  final double? width;
  final double height;
  final BoxFit fit;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPath ?? kind!.assetPath,
      width: width,
      height: height,
      fit: fit,
      semanticsLabel: semanticsLabel,
    );
  }
}
