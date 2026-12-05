# UI patterns for ERP screens

Use these rules when adding or changing a center frame. The shared shell owns the window title bar, menu, sidebar, fixed 44 px page heading, and status bar. A center frame supplies its content and actions; it does not draw another page heading or breadcrumb. Add a page title and path in `modules/shell/ShellView.ui.qml` when adding navigation.

## Visual language

- Reuse `qml/theme/Colors.qml`, `Typography.qml`, and `Theme.qml`. Navy is the navigation and heading color; orange marks the primary action or active destination. Use white surfaces on the light canvas and the existing border tokens. Avoid screen-specific copies of the palette.
- Use the shared `AzenzButton`, `AzenzTextField`, `DataGrid`, and other controls. Keep the existing compact density for tables and toolbars. Let content scroll inside its frame when the window narrows.
- Use the same title size, breadcrumb size, 44 px heading height, and page spacing on every screen. Put feature-specific status or mode information beside its relevant field, not in the shell heading.
- Nouveau document screens may show summary totals in their action footer using the shared `FinancialTotal` component: **Total HT**, **TVA**, then emphasized **Total TTC**, in that order. Use pale blue emphasis, navy text, two decimal places, and `MAD`.
- Every data table uses the Ventes header colors: `Colors.navy` background and white text. Listing grids use the compact 32 px header; editable line tables keep their 44 px row and header height. Apply the colors to line-entry tables and payment grids as well as listing grids. Keep body rows on white or canvas surfaces with standard borders; avoid pale headers with low-contrast gray labels.
- Let `DataGrid` and `SearchEntryTable` fill the space offered by their parent; scroll within the table when rows or columns exceed it. Column headers support drag resizing, with the measured header and cell content as the minimum width. Designation and description cells wrap and grow their rows instead of truncating. Unused horizontal space is assigned to a content column. Stockage Nouveau document shows the numbered index column. Ventes and Achats Nouveau document omit the type icon column.
- Listing screens such as Ventes, Achats, Stockage, and Règlements end with the compact `DataGrid` footer for row and selection information. Do not add a second footer with financial cards or duplicate creation and Retour actions below the grid. Keep the financial-card footer on Nouveau screens.

## Filter bars

- Use `qml/components/DocumentFilterBar.qml` for document listing filters. It defines the shared Ventes/Achats/Stockage layout; configure its document types and optional client or supplier fields rather than rebuilding the bar in each screen.
- Keep the fields in this order: **Code document**, optional **Code client/fournisseur** and **Client/Fournisseur**, **Type**, **Du**, **À**. Use placeholders or the control's own text; do not place separate labels before the fields. The component keeps the same 30 px control height, field widths, 8 px gaps, canvas surface, border, and 10 px inset across screens.
- Keep **Appliquer** and icon-only **Réinitialiser les filtres** together at the far right. Align them on the field row when there is room; when the frame narrows, wrap the action group to a new row and keep it right aligned. Use `qml/components/FilterActions.qml` for this action pair in other filter panels, including Règlements.

## Actions and navigation

- On Nouveau document screens, put **Retour** once in the action footer beside the final action and keep it secondary. Listing screens use the sidebar for navigation and the compact grid footer described above.
- Put creation, selection actions, refresh, print, and export in the page toolbar. The main creation or save action is orange; other actions are secondary. Disable actions that require a selection until a valid row is selected. **Imprimer** is the exception on listing screens: without a selection it prints the table's current displayed snapshot; with a selection it prints the selected detailed documents.
- Every row table on a Nouveau document screen must expose a right-click context menu that mirrors the actions valid for that table, such as **Modifier**, **Dupliquer**, **Supprimer**, **Ouvrir**, or **Retirer**. Use `SearchEntryTable.contextMenuRequested` or `DataGrid.contextMenuRequested` and keep unavailable actions disabled for read-only records.
- Use the shared filter action pattern above on every filter panel. A document-wide discount has its own Apply action within the discount group.
- The sidebar is the single module navigation surface. The shell heading reflects the destination. A page-specific Retour action leads to that page's parent; it is not a second sidebar.

## Sidebar motion and Réduire

- Collapsing and expanding the sidebar takes 220 ms with `InOutCubic` easing. Text fades during the transition. Respect `Theme.reducedMotion` so the width changes instantly when motion is disabled.
- **UX recommendation, placement not changed yet:** keep Réduire near the top, immediately under the company identity. It affects the entire navigation and should remain discoverable without scrolling. Moving it to the bottom would place it beside branding and farther from the navigation it controls. Review this with the user before relocating it.

## Review checklist

Check the expanded and collapsed sidebar, keyboard focus and tooltips, the smallest supported window, horizontal table scrolling, and the empty, loading, and populated states. Verify that labels, colors, and action placement match the patterns above before adding another screen.
