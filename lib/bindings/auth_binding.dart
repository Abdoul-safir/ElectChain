import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/organization_controller.dart';
import '../controllers/user_controller.dart';

class AuthBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<UserController>(UserController(), permanent: true);
    Get.put<AuthController>(AuthController(), permanent: true);
    Get.put<OrganizationController>(OrganizationController(), permanent: true);
  }
}
