# The naming module has no resources and therefore no provider. It is the one
# library module in this pack without an azurerm requirement — every other
# module still ships providers.tf with azurerm >= 5.0.0, < 6.0.0.
terraform {
  required_version = ">= 1.9.0, < 2.0.0"
}
