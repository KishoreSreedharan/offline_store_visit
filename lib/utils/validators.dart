String? requiredText(String? value, String label) =>
    value == null || value.trim().isEmpty ? 'Enter $label' : null;
