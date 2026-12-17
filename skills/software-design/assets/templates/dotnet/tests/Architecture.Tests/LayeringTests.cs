using System.Reflection;
using System.Text.RegularExpressions;
using NetArchTest.Rules;
using Xunit;

namespace Architecture.Tests;

// One layered rule: Domain must not depend on Infrastructure (or Application / Presentation).
// A failure message carries one machine line, `ARCH|<rule>|<TypeA>;<TypeB>`, that the
// software-design gate turns into `path:line rule message`.
public class LayeringTests
{
    private static readonly Regex Layer = new(@"(^|\.)(Infrastructure|Application|Presentation|Web|Api)(\.|$)");

    private static Assembly[] ProductionAssemblies()
    {
        var names = typeof(LayeringTests).Assembly
            .GetCustomAttributes<AssemblyMetadataAttribute>()
            .Where(m => m.Key == "ProductionAssemblies")
            .SelectMany(m => (m.Value ?? "").Split(';', StringSplitOptions.RemoveEmptyEntries));
        return names.Select(n => Assembly.Load(new AssemblyName(n))).ToArray();
    }

    [Fact]
    [Trait("Category", "Architecture")]
    public void Domain_does_not_depend_on_outer_layers()
    {
        var assemblies = ProductionAssemblies();
        var outer = assemblies.SelectMany(a => a.GetTypes())
            .Select(t => t.Namespace ?? "")
            .Where(ns => Layer.IsMatch(ns))
            .Distinct()
            .ToArray();
        if (outer.Length == 0) return; // no outer layer yet

        var result = Types.InAssemblies(assemblies)
            .That().ResideInNamespaceMatching(@"(^|\.)Domain(\.|$)")
            .ShouldNot().HaveDependencyOnAny(outer)
            .GetResult();

        Assert.True(result.IsSuccessful,
            "ARCH|domain-no-outer-layer|" + string.Join(";", result.FailingTypeNames ?? Array.Empty<string>()));
    }
}
