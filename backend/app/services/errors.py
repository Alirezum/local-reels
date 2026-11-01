"""Domain errors raised by the service layer."""

from __future__ import annotations


class ServiceError(Exception):
    """Base class for service-layer failures."""


class NotFoundError(ServiceError):
    """A requested resource does not exist."""


class InvalidInputError(ServiceError):
    """The caller supplied input the service cannot accept."""


class ConflictError(ServiceError):
    """The requested operation conflicts with existing state."""
