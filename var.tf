# region del provider
variable "aws_region" {
  description = "AWS region where everything is deployed"
  type        = string
  default     = "eu-south-2"
}

/*
variable "ejemplo_nombre_variable" {
  description = "Ejemplo de variable"
  type        = string
  default     = "valor por defecto"
}
*/
variable "vpc_cidr" {
  type = string
}

variable "azs" {
  type = list(string)
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "private_subnet_cidrs" {
  type = list(string)
}

variable "data_subnet_cidrs" {
  type = list(string)
}